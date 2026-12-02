-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/Actor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original runs process() on its own thread, which waits in two places: while the acting
-- character's sprite is still moving, and after every pass until GameScene notifies it. Here
-- process() runs in a coroutine and yields at those places (Actor.waitForSprite, waitForNotify);
-- GameScene keeps the coroutine and resumes it where the original notifies (Actor.thread*).
--
-- Java's fields `id` and `actPriority` share their names with methods, so the fields are `_id`
-- and `_actPriority`; the static fixTime() and the instance fixTime(decrement) are one function
-- (docs/PORTING.md section 9). Times are float32, as the original's.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Actor = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.Actor")
Class.implements(Actor, J.Bundlable)

Actor.TICK = 1

-- default priority values for general actor categories
-- note that some specific actors pick more specific values
-- e.g. a buff acting before all normal buffs might have priority BUFF_PRIO + 1
Actor.VFX_PRIO = 100 -- visual effects take priority
Actor.HERO_PRIO = 0 -- positive is before hero, negative after
Actor.BLOB_PRIO = -10 -- blobs act after hero, before mobs
Actor.MOB_PRIO = -20 -- mobs act between buffs and blobs
Actor.BUFF_PRIO = -30 -- buffs act last in a turn
local DEFAULT = -100 -- if no priority is given, act after all else

local FLOAT_MAX = Jm.FLOAT_MAX

-- ---------------- static state ----------------

local all: any = nil
local chars: any = nil
local current: any = nil
local ids: any = nil
local nextID = 1
local now = 0

local function statics()
	if all == nil then
		all = Class.make(J.HashSet)
		chars = Class.make(J.HashSet)
		ids = Class.make(J.SparseArray)
	end
end

local function isChar(a: any): boolean
	return Class.isA(a, J.Char)
end

-- ---------------- instance ----------------

function Actor:init()
	self.time = 0
	self._id = 0
	-- used to determine what order actors act in if their time is equal. Higher values act earlier.
	self._actPriority = DEFAULT
end

function Actor:actPriority(): number
	return self._actPriority
end

-- protected abstract boolean act()
function Actor:act(): boolean
	error("abstract method Actor.act called on " .. tostring(Class.of(self)), 2)
end

-- Always spends exactly the specified amount of time, regardless of time-influencing factors
function Actor:spendConstant(time: number)
	self.time = f32(self.time + time)
	-- if time is very close to a whole number, round to a whole number to fix errors
	local ex = math.abs(math.fmod(self.time, 1))
	if ex < f32(0.001) then
		self.time = Jm.round(self.time)
	end
end

-- sends time, but the amount can be influenced
function Actor:spend(time: number)
	self:spendConstant(time)
end

function Actor:spendToWhole()
	self.time = math.ceil(self.time)
end

function Actor:postpone(time: number)
	if self.time < f32(now + time) then
		self.time = f32(now + time)
		-- if time is very close to a whole number, round to a whole number to fix errors
		local ex = math.abs(math.fmod(self.time, 1))
		if ex < f32(0.001) then
			self.time = Jm.round(self.time)
		end
	end
end

function Actor:cooldown(): number
	return f32(self.time - now)
end

function Actor:clearTime()
	self:spendConstant(-Actor.now())
	if isChar(self) then
		for _, b in self:buffs() do
			b:spendConstant(-Actor.now())
		end
	end
end

function Actor:timeToNow()
	self.time = now
end

function Actor:diactivate()
	self.time = FLOAT_MAX
end

function Actor:onAdd() end

function Actor:onRemove() end

local TIME = "time"
local ID = "id"

function Actor:storeInBundle(bundle: any)
	bundle:put(TIME, self.time)
	bundle:put(ID, self._id)
end

function Actor:restoreFromBundle(bundle: any)
	self.time = bundle:getFloat(TIME)
	local incomingID = bundle:getInt(ID)
	if Actor.findById(incomingID) == nil then
		self._id = incomingID
	else
		self._id = nextID
		nextID += 1
	end
end

function Actor:id(): number
	if self._id > 0 then
		return self._id
	end
	self._id = nextID
	nextID += 1
	return self._id
end

-- ---------------- static members ----------------

function Actor.now(): number
	return now
end

function Actor.clear()
	statics()
	now = 0
	all:clear()
	chars:clear()
	ids:clear()
end

-- fixTime(): the static one, pulling every actor back by whole turns. fixTime(decrement) on an
-- actor is the instance one, used by it.
function Actor.fixTime(self: any?, decrement: number?)
	if self ~= nil then
		self.time = f32(self.time - (decrement :: number))
		return
	end
	statics()
	if all:isEmpty() then
		return
	end
	local min = FLOAT_MAX
	for _, a in all do
		if a.time < min then
			min = a.time
		end
	end
	-- Only pull everything back by whole numbers
	-- So that turns always align with a whole number
	min = Jm.toInt(min)
	for _, a in all do
		a:fixTime(min)
	end
	J.TargetedCell.fixTime(min)
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and all:contains(Dungeon.hero) then
		J.Statistics.duration = f32(J.Statistics.duration + min)
	end
	now = f32(now - min)
end

function Actor.init_()
	-- Actor.init() in Java: the static one (Lua's `init` is the constructor)
	local Dungeon = J.Dungeon
	Actor.add(Dungeon.hero)
	for _, mob in Dungeon.level.mobs do
		Actor.add(mob)
	end
	-- mobs need to remember their targets after every actor is added
	for _, mob in Dungeon.level.mobs do
		mob:restoreEnemy()
	end
	for _, blob in Dungeon.level.blobs:values() do
		Actor.add(blob)
	end
	current = nil
end

local NEXTID = "nextid"

function Actor.storeNextID(bundle: any)
	bundle:put(NEXTID, nextID)
end

function Actor.restoreNextID(bundle: any)
	nextID = bundle:getInt(NEXTID)
end

function Actor.resetNextID()
	nextID = 1
end

function Actor:next()
	if current == self then
		current = nil
	end
end

-- used to cancel a prior next call to ensure that acting does not progress while something is happening
-- (which we'll then call next() again at the end of)
-- Currently this is only used to solve a weird interaction between fury and time freeze
-- because fury spends time at the start of the hit chain instead of at the end.
function Actor:cancelNext()
	if current == nil then
		current = self
	end
end

function Actor.processing(): boolean
	return current ~= nil
end

function Actor.curActorPriority(): number
	return if current ~= nil then current:actPriority() else Actor.HERO_PRIO
end

Actor.keepActorThreadAlive = true

-- ---------------- the actor thread ----------------

-- Thread.interrupted(): set by GameScene to stop the thread, read and cleared here
local interruptFlag = false

-- What the thread is waiting for: "sprite" (and which), "notify", or nil while running.
Actor.waitingFor = nil :: string?
Actor.waitingSprite = nil :: any

-- sprite.wait(): wait while a character's sprite is moving. Returns true if interrupted.
function Actor.waitForSprite(sprite: any): boolean
	Actor.waitingFor = "sprite"
	Actor.waitingSprite = sprite
	local interrupted = coroutine.yield("sprite", sprite)
	Actor.waitingFor = nil
	Actor.waitingSprite = nil
	return interrupted == true
end

-- Thread.currentThread().wait() after notify(): wait for GameScene. Returns true if interrupted.
local function waitForNotify(): boolean
	Actor.waitingFor = "notify"
	local interrupted = coroutine.yield("notify")
	Actor.waitingFor = nil
	return interrupted == true
end

function Actor.process()
	statics()
	local doNext
	local interrupted = false
	repeat
		current = nil
		if not interrupted and not J.Game.switchingScene() then
			local earliest = FLOAT_MAX
			for _, actor in all do
				-- some actors will always go before others if time is equal.
				if
					actor.time < earliest
					or actor.time == earliest and (current == nil or actor:actPriority() > current:actPriority())
				then
					earliest = actor.time
					current = actor
				end
			end
		end

		if current ~= nil then
			now = current.time
			local acting = current

			if isChar(acting) and acting.sprite ~= nil then
				-- If it's character's turn to act, but its sprite
				-- is moving, wait till the movement is over
				if acting.sprite.isMoving then
					if Actor.waitForSprite(acting.sprite) then
						interrupted = true
					end
				end
			end

			interrupted = interrupted or interruptFlag
			interruptFlag = false

			if interrupted then
				doNext = false
				current = nil
			else
				doNext = acting:act()
				local hero = J.Dungeon.hero
				if doNext and (hero == nil or not hero:isAlive()) then
					doNext = false
					current = nil
				end
			end
		else
			doNext = false
		end

		if not doNext then
			interrupted = interrupted or interruptFlag
			interruptFlag = false
			if interrupted then
				current = nil
				interrupted = false
			end
			-- signals to the gamescene that actor processing is finished for now
			if waitForNotify() then
				interrupted = true
			end
		end
	until not Actor.keepActorThreadAlive
end

-- ---- what GameScene does with the thread (it owns the coroutine) ----

-- new Thread(Actor::process): a coroutine, started on the first threadNotify
function Actor.newThread(): thread
	return coroutine.create(Actor.process)
end

local function resume(co: thread, ...: any)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(debug.traceback(co, tostring(err)), 0)
	end
end

-- actorThread.notify(), and the start of the thread. Runs the thread until it waits again.
function Actor.threadNotify(co: thread)
	if coroutine.status(co) ~= "suspended" then
		return
	end
	if Actor.waitingFor == "sprite" then
		-- the thread waits for a sprite, not for the scene
		return
	end
	resume(co, false)
end

-- Called every frame: wakes a thread waiting for a sprite that stopped moving (the original's
-- sprite.notifyAll() at the end of a move).
function Actor.threadPoll(co: thread)
	if coroutine.status(co) == "suspended" and Actor.waitingFor == "sprite" then
		local sprite = Actor.waitingSprite
		if sprite == nil or not sprite.isMoving then
			resume(co, false)
		end
	end
end

-- actorThread.interrupt()
function Actor.threadInterrupt(co: thread)
	interruptFlag = true
	if coroutine.status(co) == "suspended" then
		resume(co, true)
	end
end

function Actor.threadAlive(co: thread?): boolean
	return co ~= nil and coroutine.status(co) ~= "dead"
end

-- ---------------- adding and removing ----------------

-- add(actor) at the current time; the private add(actor, time) is addAt
function Actor.add(actor: any)
	Actor.addAt(actor, now)
end

function Actor.addDelayed(actor: any, delay: number)
	Actor.addAt(actor, f32(now + math.max(delay, 0)))
end

function Actor.addAt(actor: any, time: number)
	statics()
	if all:contains(actor) then
		return
	end
	ids:put(actor:id(), actor)
	all:add(actor)
	actor.time = f32(actor.time + time)
	actor:onAdd()
	if isChar(actor) then
		chars:add(actor)
		for _, buff in actor:buffs() do
			Actor.add(buff)
		end
	end
end

function Actor.remove(actor: any)
	statics()
	if actor ~= nil then
		all:remove(actor)
		chars:remove(actor)
		actor:onRemove()
		if actor._id > 0 then
			ids:remove(actor._id)
		end
	end
end

-- 'freezes' a character in time for a specified amount of time
-- USE CAREFULLY! Manipulating time like this is useful for some gameplay effects but is tricky
function Actor.delayChar(ch: any, time: number)
	ch:spendConstant(time)
	for _, b in ch:buffs() do
		b:spendConstant(time)
	end
end

function Actor.findChar(pos: number): any
	statics()
	for _, ch in chars do
		if ch.pos == pos then
			return ch
		end
	end
	return nil
end

function Actor.findById(id: number): any
	statics()
	return ids:get(id)
end

function Actor.all(): any
	statics()
	return Class.make(J.HashSet, all)
end

function Actor.chars(): any
	statics()
	return Class.make(J.HashSet, chars)
end

return Actor
