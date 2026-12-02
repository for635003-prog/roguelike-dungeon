-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Wandmaker.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The old wandmaker and his quest (`Wandmaker.Quest`, a static nested class: its private statics
-- are locals here, its public ones fields of Wandmaker.Quest, as Ghost's). The anonymous WndQuest
-- of the introduction is a WndQuest with its hide assigned.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NPC = J.NPC
local Wandmaker = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Wandmaker", NPC)

local Quest = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Wandmaker$Quest")
Wandmaker.Quest = Quest

-- Quest's private statics
local q = {
	type = 0,
	-- 1 = corpse dust quest
	-- 2 = elemental embers quest
	-- 3 = rotberry quest

	spawned = false,

	given = false,

	questRoomSpawned = false,
}

Quest.wand1 = nil :: any
Quest.wand2 = nil :: any

function Wandmaker:init()
	NPC.init(self)
	self.spriteClass = J.WandmakerSprite

	self._properties:add(J.Char.Property.IMMOVABLE)
end

function Wandmaker:landmark(): any
	return J.Notes.Landmark.WANDMAKER
end

function Wandmaker:act(): boolean
	if J.Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		self:die(nil)
		return true
	end
	return NPC.act(self)
end

function Wandmaker:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function Wandmaker:damage(_dmg: number, _src: any)
	--do nothing
end

function Wandmaker:add(_buff: any): boolean
	return false
end

function Wandmaker:reset(): boolean
	return true
end

function Wandmaker:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local hero = Dungeon.hero
	self.sprite:turnTo(self.pos, hero.pos)

	if c ~= hero then
		return true
	end

	if q.given then
		local item
		if q.type == 2 then
			item = hero.belongings:getItem(J.Embers)
		elseif q.type == 3 then
			item = hero.belongings:getItem(J.Rotberry.Seed)
		else
			item = hero.belongings:getItem(J.CorpseDust)
		end

		if item ~= nil then
			J.Game.runOnRenderThread(function()
				J.GameScene.show(Class.make(J.WndWandmaker, self, item))
			end)
		else
			local msg
			local heroName = Messages.titleCase(hero:name())
			if q.type == 2 then
				msg = Messages.get(self, "reminder_ember", heroName)
			elseif q.type == 3 then
				msg = Messages.get(self, "reminder_berry", heroName)
			else
				msg = Messages.get(self, "reminder_dust", heroName)
			end
			J.Game.runOnRenderThread(function()
				J.GameScene.show(Class.make(J.WndQuest, self, msg))
			end)
		end
	else
		local msg1 = ""
		local msg2 = ""
		local cls = hero.heroClass:name()
		if cls == "WARRIOR" then
			msg1 ..= Messages.get(self, "intro_warrior")
		elseif cls == "ROGUE" then
			msg1 ..= Messages.get(self, "intro_rogue")
		elseif cls == "MAGE" then
			msg1 ..= Messages.get(self, "intro_mage", Messages.titleCase(hero:name()))
		elseif cls == "HUNTRESS" then
			msg1 ..= Messages.get(self, "intro_huntress")
		elseif cls == "DUELIST" then
			msg1 ..= Messages.get(self, "intro_duelist")
		elseif cls == "CLERIC" then
			msg1 ..= Messages.get(self, "intro_cleric")
		end

		msg1 ..= Messages.get(self, "intro_1")

		if q.type == 1 then
			msg2 ..= Messages.get(self, "intro_dust")
		elseif q.type == 2 then
			msg2 ..= Messages.get(self, "intro_ember")
		elseif q.type == 3 then
			msg2 ..= Messages.get(self, "intro_berry")
		end

		msg2 ..= Messages.get(self, "intro_2")
		local msg1Final = msg1
		local msg2Final = msg2

		J.Game.runOnRenderThread(function()
			local WndQuest = J.WndQuest
			local wnd = Class.make(WndQuest, self, msg1Final)
			wnd.hide = function(w: any)
				WndQuest.hide(w)
				J.GameScene.show(Class.make(WndQuest, self, msg2Final))
			end
			J.GameScene.show(wnd)
		end)

		q.given = true
	end

	return true
end

-- ---------------- Quest ----------------

function Quest.reset()
	q.spawned = false
	q.type = 0

	Quest.wand1 = nil
	Quest.wand2 = nil
end

local NODE = "wandmaker"

local SPAWNED = "spawned"
local TYPE = "type"
local GIVEN = "given"
local WAND1 = "wand1"
local WAND2 = "wand2"

local RITUALPOS = "ritualpos"

function Quest.storeInBundle(bundle: any)
	local node = Class.make(J.Bundle)

	node:put(SPAWNED, q.spawned)

	if q.spawned then
		node:put(TYPE, q.type)

		node:put(GIVEN, q.given)

		node:put(WAND1, Quest.wand1)
		node:put(WAND2, Quest.wand2)

		if q.type == 2 then
			node:put(RITUALPOS, J.CeremonialCandle.ritualPos)
		end
	end

	bundle:put(NODE, node)
end

function Quest.restoreFromBundle(bundle: any)
	local node = bundle:getBundle(NODE)

	-- `!node.isNull() && (spawned = node.getBoolean(SPAWNED))`
	if not node:isNull() then
		q.spawned = node:getBoolean(SPAWNED)
	end
	if not node:isNull() and q.spawned then
		q.type = node:getInt(TYPE)

		q.given = node:getBoolean(GIVEN)

		Quest.wand1 = node:get(WAND1)
		Quest.wand2 = node:get(WAND2)

		if q.type == 2 then
			J.CeremonialCandle.ritualPos = node:getInt(RITUALPOS)
		end
	else
		Quest.reset()
	end
end

function Quest.spawnWandmaker(level: any, room: any)
	if q.questRoomSpawned then
		q.questRoomSpawned = false

		local Terrain = J.Terrain
		local npc = Class.make(Wandmaker)
		local validPos
		--Do not spawn wandmaker on the entrance, in front of a door, or on bad terrain.
		local tries = 0
		local dist = 2
		repeat
			validPos = true
			if tries > 30 and dist > 0 then
				tries = 0
				dist -= 1
			end
			npc.pos = level:pointToCell(room:random(dist))
			if npc.pos == level:entrance() or level.solid[npc.pos] then
				validPos = false
			end
			for _, i in J.PathFinder.NEIGHBOURS4 do
				if level.map[npc.pos + i] == Terrain.DOOR then
					validPos = false
				end
			end
			if
				level.traps:get(npc.pos) ~= nil
				or not level.passable[npc.pos]
				or level.map[npc.pos] == Terrain.EMPTY_SP
			then
				validPos = false
			end
			tries += 1
		until validPos
		level.mobs:add(npc)

		q.spawned = true

		q.given = false
		local Generator = J.Generator
		local WAND = Generator.Category.WAND
		Quest.wand1 = Generator.random(WAND)
		Quest.wand1.cursed = false
		Quest.wand1:upgrade()

		Quest.wand2 = Generator.random(WAND)
		local toUndo = Class.make(J.ArrayList)
		while Class.of(Quest.wand2) == Class.of(Quest.wand1) do
			toUndo:add(Quest.wand2)
			Quest.wand2 = Generator.random(WAND)
		end
		for _, i in toUndo do
			Generator.undoDrop(i)
		end
		Quest.wand2.cursed = false
		Quest.wand2:upgrade()
	end
end

function Quest.spawnRoom(rooms: any): any
	local Dungeon = J.Dungeon
	q.questRoomSpawned = false
	if not q.spawned and (q.type ~= 0 or (Dungeon.depth > 6 and J.Random.Int(10 - Dungeon.depth) == 0)) then
		-- decide between 1,2, or 3 for quest type.
		if q.type == 0 then
			q.type = J.Random.Int(3) + 1
		end

		if q.type == 2 then
			rooms:add(Class.make(J.RitualSiteRoom))
		elseif q.type == 3 then
			rooms:add(Class.make(J.RotGardenRoom))
		else
			rooms:add(Class.make(J.MassGraveRoom))
		end

		q.questRoomSpawned = true
	end
	return rooms
end

--quest is active if:
function Quest.active(): boolean
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	local level = Dungeon.level
	--it is not completed
	if Quest.wand1 == nil or Quest.wand2 == nil or not Class.isA(level, J.RegularLevel) or hero == nil then
		return false
	end

	--and...
	if q.type == 1 then
		--hero is in the mass grave room
		if Class.isA(level:room(hero.pos), J.MassGraveRoom) then
			return true
		end

		--or if they are corpse dust cursed
		local DustGhostSpawner = J.CorpseDust.DustGhostSpawner
		for _, b in hero:buffs() do
			if Class.isA(b, DustGhostSpawner) then
				return true
			end
		end

		return false
	elseif q.type == 2 then
		--hero has summoned the newborn elemental
		local Newborn = J.Elemental.NewbornFireElemental
		for _, m in level.mobs do
			if Class.isA(m, Newborn) then
				return true
			end
		end

		--or hero is in the ritual room and all 4 candles are with them
		local RitualSiteRoom = J.RitualSiteRoom
		if Class.isA(level:room(hero.pos), RitualSiteRoom) then
			local CeremonialCandle = J.CeremonialCandle
			local candles = 0
			if hero.belongings:getItem(CeremonialCandle) ~= nil then
				candles += hero.belongings:getItem(CeremonialCandle):quantity()
			end

			if candles >= 4 then
				return true
			end

			for _, h in level.heaps:valueList() do
				if Class.isA(level:room(h.pos), RitualSiteRoom) then
					for _, i in h.items do
						if Class.isA(i, CeremonialCandle) then
							candles += i:quantity()
						end
					end
				end
			end

			if candles >= 4 then
				return true
			end
		end

		return false
	else
		--hero is in the rot garden room and the rot heart is alive
		if Class.isA(level:room(hero.pos), J.RotGardenRoom) then
			local RotHeart = J.RotHeart
			for _, m in level.mobs do
				if Class.isA(m, RotHeart) then
					return true
				end
			end
		end

		return false
	end
end

function Quest.complete()
	Quest.wand1 = nil
	Quest.wand2 = nil

	J.Notes.remove(J.Notes.Landmark.WANDMAKER)
	--other quests award score when their boss is defeated
	if q.type == 1 then
		J.Statistics.questScores[1] += 2000
	end
end

return Wandmaker
