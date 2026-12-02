-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Ghost.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sad ghost and its quest (`Ghost.Quest`, a static nested class: its private statics are
-- locals here, its public ones fields of Ghost.Quest). Its Wandering is `Ghost.Wandering`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local NPC = J.NPC
local Ghost = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost", NPC)

local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost$Wandering", J.Mob.Wandering))
Ghost.Wandering = Wandering

local Quest = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Ghost$Quest")
Ghost.Quest = Quest

-- Quest's private statics
local q = {
	spawned = false,
	type = 0,
	given = false,
	processed = false,
	depth = 0,
}

Quest.weapon = nil :: any
Quest.armor = nil :: any
Quest.enchant = nil :: any
Quest.glyph = nil :: any

-- the level's music again once the quest music has faded
local function fadeToLevelMusic()
	J.Music.INSTANCE:fadeOut(1, function()
		if J.Dungeon.level ~= nil then
			J.Dungeon.level:playLevelMusic()
		end
	end)
end

function Ghost:init()
	NPC.init(self)
	self.spriteClass = J.GhostSprite

	self.flying = true

	self.WANDERING = Class.make(Wandering, self)
	self.state = self.WANDERING

	--not actually large of course, but this makes the ghost stick to the exit room
	self._properties:add(J.Char.Property.LARGE)
end

function Wandering:randomDestination(): number
	local Dungeon = J.Dungeon
	local pos = J.Mob.Wandering.randomDestination(self)
	--cannot wander onto heaps or the level exit
	if Dungeon.level.heaps:get(pos) ~= nil or pos == Dungeon.level:exit() then
		return -1
	end
	return pos
end

function Ghost:landmark(): any
	return J.Notes.Landmark.GHOST
end

function Ghost:act(): boolean
	if J.Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		self:die(nil)
		J.Notes.remove(self:landmark())
		return true
	end
	return NPC.act(self)
end

function Ghost:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function Ghost:speed(): number
	return f32(0.5)
end

function Ghost:chooseEnemy(): any
	return nil
end

function Ghost:damage(_dmg: number, _src: any)
	--do nothing
end

function Ghost:add(_buff: any): boolean
	return false
end

function Ghost:reset(): boolean
	return true
end

function Ghost:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	self.sprite:turnTo(self.pos, c.pos)

	J.Sample.INSTANCE:play(J.Assets.Sounds.GHOST)

	if c ~= Dungeon.hero then
		return NPC.interact(self, c)
	end

	if q.given then
		if Quest.weapon ~= nil then
			if q.processed then
				J.Game.runOnRenderThread(function()
					J.GameScene.show(Class.make(J.WndSadGhost, self, q.type))
				end)
			else
				J.Game.runOnRenderThread(function()
					local key = if q.type == 2 then "gnoll_2" elseif q.type == 3 then "crab_2" else "rat_2"
					J.GameScene.show(Class.make(J.WndQuest, self, Messages.get(self, key)))
				end)
			end
		end
	else
		local questBoss
		local txt_quest
		local heroName = Messages.titleCase(Dungeon.hero:name())

		if q.type == 2 then
			questBoss = Class.make(J.GnollTrickster)
			txt_quest = Messages.get(self, "gnoll_1", heroName)
		elseif q.type == 3 then
			questBoss = Class.make(J.GreatCrab)
			txt_quest = Messages.get(self, "crab_1", heroName)
		else
			questBoss = Class.make(J.FetidRat)
			txt_quest = Messages.get(self, "rat_1", heroName)
		end

		questBoss.pos = Dungeon.level:randomRespawnCell(self)

		if questBoss.pos ~= -1 then
			J.GameScene.add(questBoss)
			q.given = true
			J.Game.runOnRenderThread(function()
				local wnd = Class.make(J.WndQuest, self, txt_quest)
				local WndQuest = J.WndQuest
				wnd.hide = function(w: any)
					WndQuest.hide(w)
					fadeToLevelMusic()
				end
				J.GameScene.show(wnd)
			end)
		end
	end

	return true
end

-- ---------------- Quest ----------------

function Quest.reset()
	q.spawned = false

	Quest.weapon = nil
	Quest.armor = nil
	Quest.enchant = nil
	Quest.glyph = nil
end

local NODE = "sadGhost"

local SPAWNED = "spawned"
local TYPE = "type"
local GIVEN = "given"
local PROCESSED = "processed"
local DEPTH = "depth"
local WEAPON = "weapon"
local ARMOR = "armor"
local ENCHANT = "enchant"
local GLYPH = "glyph"

function Quest.storeInBundle(bundle: any)
	local node = Class.make(J.Bundle)

	node:put(SPAWNED, q.spawned)

	if q.spawned then
		node:put(TYPE, q.type)

		node:put(GIVEN, q.given)
		node:put(DEPTH, q.depth)
		node:put(PROCESSED, q.processed)

		node:put(WEAPON, Quest.weapon)
		node:put(ARMOR, Quest.armor)

		if Quest.enchant ~= nil then
			node:put(ENCHANT, Quest.enchant)
			node:put(GLYPH, Quest.glyph)
		end
	end

	bundle:put(NODE, node)
end

function Quest.restoreFromBundle(bundle: any)
	local node = bundle:getBundle(NODE)

	q.spawned = if node:isNull() then q.spawned else node:getBoolean(SPAWNED)
	if not node:isNull() and q.spawned then
		q.type = node:getInt(TYPE)
		q.given = node:getBoolean(GIVEN)
		q.processed = node:getBoolean(PROCESSED)

		q.depth = node:getInt(DEPTH)

		Quest.weapon = node:get(WEAPON)
		Quest.armor = node:get(ARMOR)

		if node:contains(ENCHANT) then
			Quest.enchant = node:get(ENCHANT)
			Quest.glyph = node:get(GLYPH)
		end
	else
		Quest.reset()
	end
end

function Quest.spawn(level: any, room: any)
	local Dungeon = J.Dungeon
	local Random = J.Random
	if not q.spawned and Dungeon.depth > 1 and Random.Int(5 - Dungeon.depth) == 0 then
		local ghost = Class.make(Ghost)
		repeat
			ghost.pos = level:pointToCell(room:random())
		until not (
				ghost.pos == -1
				or level.solid[ghost.pos]
				or not level.openSpace[ghost.pos]
				or ghost.pos == level:exit()
			)
		level.mobs:add(ghost)

		q.spawned = true
		--dungeon depth determines type of quest.
		--depth2=fetid rat, 3=gnoll trickster, 4=great crab
		q.type = Dungeon.depth - 1

		q.given = false
		q.processed = false
		q.depth = Dungeon.depth

		--50%:tier2, 30%:tier3, 15%:tier4, 5%:tier5
		local armorTier = Random.chances(J.JArray.of(0, 0, 10, 6, 3, 1))
		if armorTier == 3 then
			Quest.armor = Class.make(J.MailArmor)
		elseif armorTier == 4 then
			Quest.armor = Class.make(J.ScaleArmor)
		elseif armorTier == 5 then
			Quest.armor = Class.make(J.PlateArmor)
		else
			Quest.armor = Class.make(J.LeatherArmor)
		end
		--50%:tier2, 30%:tier3, 15%:tier4, 5%:tier5
		local wepTier = Random.chances(J.JArray.of(0, 0, 10, 6, 3, 1))
		local Generator = J.Generator
		Quest.weapon = Generator.random(Generator.wepTiers[wepTier - 1])

		--clear weapon's starting properties
		Quest.weapon:level(0)
		Quest.weapon:enchant(nil)
		Quest.weapon.cursed = false

		--50%:+0, 30%:+1, 15%:+2, 5%:+3
		local itemLevelRoll = Random.Float()
		local itemLevel
		if itemLevelRoll < f32(0.5) then
			itemLevel = 0
		elseif itemLevelRoll < f32(0.8) then
			itemLevel = 1
		elseif itemLevelRoll < f32(0.95) then
			itemLevel = 2
		else
			itemLevel = 3
		end
		Quest.weapon:upgrade(itemLevel)
		Quest.armor:upgrade(itemLevel)

		-- 20% base chance to be enchanted, stored separately so status isn't revealed early
		--we generate first so that the outcome doesn't affect the number of RNG rolls
		Quest.enchant = J.Weapon.Enchantment.random()
		Quest.glyph = J.Armor.Glyph.random()

		local ParchmentScrap = J.ParchmentScrap
		local multiplier = ParchmentScrap.enchantChanceMultiplier()
		local enchantRoll = Random.Float()
		if enchantRoll > f32(f32(0.2) * multiplier) then
			Quest.enchant = nil
			Quest.glyph = nil
		end
	end
end

function Quest.process()
	local Dungeon = J.Dungeon
	if q.spawned and q.given and not q.processed and (q.depth == Dungeon.depth) then
		J.GLog.n(J.Messages.get(Ghost, "find_me"))
		J.Sample.INSTANCE:play(J.Assets.Sounds.GHOST)
		q.processed = true
		J.Statistics.questScores[0] += 1000

		J.Game.runOnRenderThread(fadeToLevelMusic)
	end
end

function Quest.active(): boolean
	return q.spawned and q.given and not q.processed and q.depth == J.Dungeon.depth
end

function Quest.complete()
	Quest.weapon = nil
	Quest.armor = nil

	J.Notes.remove(J.Notes.Landmark.GHOST)
end

function Quest.processed(): boolean
	return q.spawned and q.processed
end

function Quest.completed(): boolean
	return Quest.processed() and Quest.weapon == nil and Quest.armor == nil
end

return Ghost
