-- The boss floors of the smoke run (tests/lib/smoke_play.luau): the hero goes where the fight
-- starts (Goo's sewer, Tengu's cell through its locked door, DM-300's pylons, the Dwarf King's hall,
-- Yog-Dzewa's hall), fights by clicks, and the fight is sped up through the game's own damage():
-- the boss while it can be hurt, else what keeps it safe (DM-300's pylons, the King's summons,
-- Yog's fists), until the boss is beaten and the level opens, as it opens for a player.
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local C = require("./smoke_client")
local I = C.internal

local M = {}

local function levelName(): string
	return Class.simpleName(Class.of(J.Dungeon.level) :: any)
end

local function theBoss(): any
	local Char = J.Char
	for _, m in J.Dungeon.level.mobs do
		if m:isAlive() and Char.hasProp(m, Char.Property.BOSS) then
			return m
		end
	end
	return nil
end
M.theBoss = theBoss

-- every locked door the hero holds a key for, tapped until it opens (Hero.handle: Unlock)
function M.openDoors(Act: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	Act.pickUpAll(J.IronKey)
	local l = Dungeon.level
	for c = 0, l:length() - 1 do
		if l.map[c] == Terrain.LOCKED_DOOR and J.Notes.keyCount(Class.make(J.IronKey, Dungeon.depth)) > 0 then
			for _ = 1, 3 do
				if l.map[c] ~= Terrain.LOCKED_DOOR or not I.inGame() then
					break
				end
				I.clickCell(c)
				Act.handleWindows()
			end
		end
	end
end

-- the hero to where the boss's fight starts
local function approach(Act: any)
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	local name = levelName()
	if name == "PrisonBossLevel" then
		M.openDoors(Act)
		local l = Dungeon.level
		-- Tengu's cell: below its door (tenguCell = (6, 23, 15, 32), the center (10, 27))
		local center = l:pointToCell(Class.make(J.Point, 10, 27))
		I.walkToward(center, function(): boolean
			return theBoss() ~= nil
		end, 30)
		if theBoss() == nil then
			I.note("Tengu's cell not reached by walking: the hero is put inside it")
			I.putHero(center + l:width())
			I.settle()
		end
		return
	end
	-- DM-300, the Dwarf King and Yog-Dzewa come when the level seals: near a pylon, inside the
	-- King's hall (its arena is (1, 25, 14, 38) of a 15 wide map), two cells off the entrance
	local l = Dungeon.level
	local trigger = -1
	if name == "CavesBossLevel" then
		trigger = J.CavesBossLevel.pylonPositions[0]
	elseif name == "CityBossLevel" then
		trigger = 7 + 34 * l:width()
	elseif name == "HallsBossLevel" then
		trigger = l:exit()
	end
	if trigger ~= -1 and not l.locked then
		I.walkToward(trigger, function(): boolean
			return l.locked or theBoss() ~= nil
		end, 30, true)
		if not l.locked and theBoss() == nil then
			I.note("the boss's hall not reached by walking: the hero is put in it")
			if name == "HallsBossLevel" then
				for c = 0, l:length() - 1 do
					if l.passable[c] and l:distance(c, l:entrance()) == 3 then
						trigger = c
						break
					end
				end
			end
			I.putHero(trigger)
			I.settle()
		end
	end
	local boss = theBoss()
	if boss == nil then
		return
	end
	I.walkToward(boss.pos, function(): boolean
		return Dungeon.level:distance(hero.pos, boss.pos) <= 2 or not boss:isAlive()
	end, 30, true)
	if Dungeon.level:distance(hero.pos, boss.pos) > 3 and boss:isAlive() then
		I.note("the boss not reached by walking: the hero is put next to it")
		I.putHero(boss.pos)
		I.settle()
	end
end

-- Tengu's pause: the hero back to the top of the start hallway (startHallway = (9, 7, 12, 24))
local function tenguPause(): boolean
	local Dungeon = J.Dungeon
	local l = Dungeon.level
	if levelName() ~= "PrisonBossLevel" or l._state == nil or l._state:name() ~= "FIGHT_PAUSE" then
		return false
	end
	local cell = l:pointToCell(Class.make(J.Point, 10, 8))
	I.walkToward(cell, function(): boolean
		return l._state:name() ~= "FIGHT_PAUSE"
	end, 20)
	if l._state:name() == "FIGHT_PAUSE" then
		I.note("Tengu's pause: the hero is put at the top of the hallway")
		I.putHero(cell)
		I.settle()
	end
	return true
end

-- the hero away from the boss, and what guards it called after the hero (Mob.beckon, as a noise
-- calls mobs) or teleported off: Yog's fists cannot be hurt within four cells of the eye
local function lure(boss: any)
	local Dungeon = J.Dungeon
	local l = Dungeon.level
	local hero = Dungeon.hero
	local best, bestD = -1, math.huge
	for c = 0, l:length() - 1 do
		local d = l:distance(c, boss.pos)
		if l.passable[c] and not l.pit[c] and J.Actor.findChar(c) == nil and d >= 7 and d <= 9 then
			local h = l:distance(c, hero.pos)
			if h < bestD then
				best, bestD = c, h
			end
		end
	end
	if best ~= -1 and l:distance(hero.pos, boss.pos) < 7 then
		I.putHero(best)
		I.settle()
	end
	local guards = {}
	for _, m in l.mobs do
		if m ~= boss and m:isAlive() and m.alignment == J.Char.Alignment.ENEMY then
			m:beckon(hero.pos)
			if m:isInvulnerable(J.Hero) then
				table.insert(guards, m)
			end
		end
	end
	-- a ranged fist shoots from beside the eye and never follows: sent off by a teleport, as a
	-- thrown scroll of teleportation would send it
	for _, m in guards do
		J.ScrollOfTeleportation.teleportChar(m)
	end
end

-- every enemy that can be hurt now, hurt (what keeps the boss safe); false when none could be
local function hurtOthers(boss: any): boolean
	local Dungeon, Char = J.Dungeon, J.Char
	local hero = Dungeon.hero
	local list = {}
	for _, m in Dungeon.level.mobs do
		if m ~= boss and m:isAlive() and m.alignment == Char.Alignment.ENEMY then
			table.insert(list, m)
		end
	end
	local hurt = false
	for _, m in list do
		if m:isAlive() and not m:isInvulnerable(J.Hero) then
			m:damage(math.max(1, m.HT // 2), hero)
			hurt = true
		end
	end
	return hurt
end

local function opened(): boolean
	local l = J.Dungeon.level
	local exit = l:exit()
	return theBoss() == nil and not l.locked and exit ~= nil and exit >= 0
end

function M.fight(Act: any)
	local Dungeon = J.Dungeon
	approach(Act)
	local boss = theBoss()
	if boss == nil and opened() then
		I.log("the boss fell on the way")
		return
	end
	if boss ~= nil then
		I.log(
			string.format("boss %s at %d HP %d/%d", Class.simpleName(Class.of(boss) :: any), boss.pos, boss.HP, boss.HT)
		)
		-- a few rounds by clicks, as a player fights
		for _ = 1, 6 do
			if not boss:isAlive() or not I.inGame() then
				break
			end
			if Dungeon.level:adjacent(boss.pos, Dungeon.hero.pos) then
				I.clickCell(boss.pos)
			else
				Act.wait()
			end
			Act.handleWindows()
		end
	end
	for round = 1, 400 do
		if not I.inGame() then
			return
		end
		Act.handleWindows()
		if opened() then
			I.log("the boss is beaten after " .. round .. " rounds")
			-- what the boss left (Yog's demons and larvae) is cleared, as a player clears it
			for _ = 1, 10 do
				if not hurtOthers(nil) then
					break
				end
				Act.wait()
			end
			return
		end
		boss = theBoss()
		if round % 50 == 0 then
			-- how the fight stands, for a floor that does not open
			local others = {}
			for _, m in Dungeon.level.mobs do
				if m ~= boss and m:isAlive() and m.alignment == J.Char.Alignment.ENEMY then
					table.insert(
						others,
						string.format(
							"%s@%d%s",
							Class.simpleName(Class.of(m) :: any),
							m.pos,
							if m:isInvulnerable(J.Hero) then "(safe)" else ""
						)
					)
				end
			end
			I.log(
				string.format(
					"round %d: boss %s, hero at %d, others %s",
					round,
					if boss == nil
						then "none"
						else string.format(
							"HP %d%s",
							boss.HP,
							if boss:isInvulnerable(J.Hero) then " (safe)" else ""
						),
					Dungeon.hero.pos,
					table.concat(others, " ")
				)
			)
		end
		local enemy = I.adjacentEnemy()
		if enemy ~= nil then
			I.clickCell(enemy.pos)
		end
		if boss == nil then
			if not tenguPause() then
				hurtOthers(nil)
			end
		elseif boss:isAlive() then
			-- (the taps above may have finished it: a dead Goo hurt again would seal its floor)
			if boss:isInvulnerable(J.Hero) then
				if not hurtOthers(boss) then
					lure(boss)
				end
			else
				boss:damage(math.max(1, boss.HT // 6), Dungeon.hero)
			end
		end
		Act.wait()
	end
	local l = Dungeon.level
	boss = theBoss()
	I.finding(
		"budget",
		string.format(
			"the boss floor did not open in 400 rounds: boss %s, locked %s, state %s",
			if boss == nil then "none" else Class.simpleName(Class.of(boss) :: any) .. " HP " .. boss.HP,
			tostring(l.locked),
			if l._state ~= nil and type(l._state) == "table" and l._state.name then l._state:name() else "-"
		)
	)
end

return M
