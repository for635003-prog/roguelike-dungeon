-- The turn system: who acts next, ties by priority, float32 time with the original's rounding,
-- fixTime, ids, and the actor thread as a coroutine that waits where the original waits.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

-- Bundlable comes with the save package (#16)
if not J.has("Bundlable") then
	rawset(J, "Bundlable", Class.interface("com.watabou.utils.Bundlable"))
end

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- the little of Dungeon, Statistics and Game that Actor reads
local fakeHero = {
	isAlive = function()
		return true
	end,
}
local function fakes()
	rawset(J, "Dungeon", { hero = fakeHero })
	rawset(J, "Statistics", { duration = 0 })
	-- noosa's Game asks its instance whether a scene switch is pending: give it one that is not
	local Game = J.Game
	if Game.instance == nil then
		Game.instance = { requestedReset = false }
	end
end

-- an actor that records its turns and spends `step` each time; `waits` makes it end its turn
-- the way the hero does (act() returns false and it stays current until next())
local function scripted(log: { string }, name: string, step: number, priority: number?, waits: boolean?)
	local a = Class.make(J.Actor)
	if priority then
		a._actPriority = priority
	end
	a.act = function(self)
		table.insert(log, name .. "@" .. tostring(J.Actor.now()))
		self:spend(step)
		return not waits
	end
	return a
end

-- runs the actor thread until it has made `turns` turns, playing GameScene: notify the thread,
-- and when it waits with the hero current, let the hero finish (hero.next()) and notify again
local function run(turns: number, log: { string }, hero: any)
	local Actor = J.Actor
	local co = Actor.newThread()
	local guard = 0
	Actor.keepActorThreadAlive = true
	while #log < turns and guard < 100 do
		guard += 1
		Actor.threadNotify(co)
		hero:next()
	end
	Actor.keepActorThreadAlive = false
	Actor.threadNotify(co)
	Actor.keepActorThreadAlive = true
	check(not Actor.threadAlive(co), "the thread ends when keepActorThreadAlive is cleared")
end

local tests = {
	["the earliest actor acts, ties go to the higher priority"] = function()
		fakes()
		local Actor = J.Actor
		Actor.clear()
		local log = {}
		Actor.add(scripted(log, "mob", 1, Actor.MOB_PRIO))
		local hero = scripted(log, "hero", 1, Actor.HERO_PRIO, true)
		Actor.add(hero)
		Actor.add(scripted(log, "slow", 2, Actor.MOB_PRIO))
		Actor.add(scripted(log, "buff", 1, Actor.BUFF_PRIO))
		run(10, log, hero)
		check(
			table.concat(log, " ", 1, 10) == "hero@0 mob@0 slow@0 buff@0 hero@1 mob@1 buff@1 hero@2 mob@2 slow@2",
			"order: " .. table.concat(log, " ")
		)
	end,
	["time is float32 and snaps to whole turns within 0.001"] = function()
		fakes()
		local Actor = J.Actor
		Actor.clear()
		local a = Class.make(J.Actor)
		for _ = 1, 3 do
			a:spendConstant(1 / 3)
		end
		check(a.time == 1, "three thirds snap to 1, got " .. string.format("%.9g", a.time))
		a:spendConstant(0.25)
		check(a.time == J.Jm.f32(1.25), "a quarter stays")
		a:spendConstant(0.7)
		check(a.time == J.Jm.f32(J.Jm.f32(1.25) + 0.7), "float32 sum " .. string.format("%.9g", a.time))
	end,
	["fixTime pulls every actor back by whole turns"] = function()
		fakes()
		local Actor = J.Actor
		Actor.clear()
		local a, b = Class.make(J.Actor), Class.make(J.Actor)
		Actor.add(a)
		Actor.add(b)
		a:spendConstant(5.5)
		b:spendConstant(7)
		Actor.fixTime()
		check(a.time == 0.5 and b.time == 2, "times " .. a.time .. " " .. b.time)
	end,
	["ids come in order and a restored id that is taken gets a new one"] = function()
		fakes()
		local Actor = J.Actor
		Actor.clear()
		Actor.resetNextID()
		local a, b = Class.make(J.Actor), Class.make(J.Actor)
		Actor.add(a)
		Actor.add(b)
		check(a:id() == 1 and b:id() == 2 and Actor.findById(2) == b, "ids")
		local saved = {
			getFloat = function()
				return 3
			end,
			getInt = function()
				return 1
			end,
		}
		local c = Class.make(J.Actor)
		c:restoreFromBundle(saved)
		check(c:id() == 3 and c.time == 3, "a taken id is replaced")
		Actor.remove(a)
		check(Actor.findById(1) == nil, "removed from the ids")
	end,
	["the thread waits for a moving sprite and for the scene"] = function()
		fakes()
		local Actor = J.Actor
		Actor.clear()
		local log = {}
		local sprite = { isMoving = true }
		-- a stand-in Char: Actor checks instanceof Char
		local Char = Class.new("spec.actor.Char", J.Actor)
		rawset(J, "Char", Char)
		function Char:buffs()
			return {}
		end
		local ch = Class.make(Char)
		ch.sprite = sprite
		ch.act = function(self)
			table.insert(log, "ch")
			self:spend(1)
			-- ends its turn and waits for input, as the hero does
			return false
		end
		Actor.add(ch)
		local co = Actor.newThread()
		Actor.threadNotify(co)
		check(#log == 0 and Actor.waitingFor == "sprite", "waits while the sprite moves")
		Actor.threadNotify(co)
		check(#log == 0, "a notify does not wake a thread waiting for a sprite")
		sprite.isMoving = false
		Actor.threadPoll(co)
		check(#log == 1 and Actor.waitingFor == "notify", "acts once the sprite stops, then waits for the scene")
		check(Actor.processing(), "the actor that returned false stays current")
		ch:next()
		check(not Actor.processing(), "next() releases it")
		Actor.threadInterrupt(co)
		rawset(J, "Char", nil)
	end,
}

-- every test leaves J as it found it: later specs use the real Dungeon, Statistics and Char
for name, fn in tests do
	tests[name] = function()
		local saved = {
			Dungeon = rawget(J, "Dungeon"),
			Statistics = rawget(J, "Statistics"),
			Char = rawget(J, "Char"),
		}
		local ok, err = pcall(fn)
		for k, v in saved do
			rawset(J, k, v)
		end
		if not ok then
			error(err, 0)
		end
	end
end

return tests
