-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Blacksmith.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The troll blacksmith and his quest (`Blacksmith.Quest`, a static nested class: its private
-- statics are locals here, its public ones fields of Blacksmith.Quest, as Ghost's; the private
-- field `type` and the method `Type()` keep their names). The anonymous WndQuest of the
-- introduction is a WndQuest with its hide assigned.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local NPC = J.NPC
local Blacksmith = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Blacksmith", NPC)

local Quest = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Blacksmith$Quest")
Blacksmith.Quest = Quest

Quest.CRYSTAL = 1
Quest.GNOLL = 2
Quest.FUNGI = 3 --The fungi quest is not implemented, only exists partially in code

-- Quest's private statics
local q = {
	type = 0,

	--quest state information
	spawned = false,
	given = false,
	started = false,
	bossBeaten = false,
	completed = false,
}

--reward tracking. Stores remaining favor, the pickaxe, and how many of each reward has been chosen
Quest.favor = 0
Quest.pickaxe = nil :: any
Quest.freePickaxe = false
Quest.reforges = 0
Quest.hardens = 0
Quest.upgrades = 0
Quest.smiths = 0

--pre-generate these so they are consistent between seeds
Quest.smithRewards = nil :: any
Quest.smithEnchant = nil :: any
Quest.smithGlyph = nil :: any

function Blacksmith:init()
	NPC.init(self)
	self.spriteClass = J.BlacksmithSprite

	self._properties:add(J.Char.Property.IMMOVABLE)
end

function Blacksmith:landmark(): any
	return if not Quest.completed() or Quest.rewardsAvailable() then J.Notes.Landmark.TROLL else nil
end

function Blacksmith:act(): boolean
	if J.Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		self:die(nil)
		J.Notes.remove(self:landmark())
		return true
	elseif not Quest.rewardsAvailable() and Quest.completed() then
		J.Notes.remove(self:landmark())
	end
	return NPC.act(self)
end

function Blacksmith:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Messages = J.Messages

	self.sprite:turnTo(self.pos, c.pos)

	if c ~= Dungeon.hero then
		return true
	end

	if not q.given then
		local msg1 = ""
		local msg2 = ""

		local cls = Dungeon.hero.heroClass:name()
		if cls == "WARRIOR" then
			msg1 ..= Messages.get(Blacksmith, "intro_quest_warrior")
		elseif cls == "MAGE" then
			msg1 ..= Messages.get(Blacksmith, "intro_quest_mage")
		elseif cls == "ROGUE" then
			msg1 ..= Messages.get(Blacksmith, "intro_quest_rogue")
		elseif cls == "HUNTRESS" then
			msg1 ..= Messages.get(Blacksmith, "intro_quest_huntress")
		elseif cls == "DUELIST" then
			msg1 ..= Messages.get(Blacksmith, "intro_quest_duelist")
		elseif cls == "CLERIC" then
			msg1 ..= Messages.get(Blacksmith, "intro_quest_cleric")
		end

		msg1 ..= "\n\n" .. Messages.get(Blacksmith, "intro_quest_start")

		if q.type == Quest.CRYSTAL then
			msg2 ..= Messages.get(Blacksmith, "intro_quest_crystal")
		elseif q.type == Quest.GNOLL then
			msg2 ..= Messages.get(Blacksmith, "intro_quest_gnoll")
		elseif q.type == Quest.FUNGI then
			msg2 ..= Messages.get(Blacksmith, "intro_quest_fungi")
		end

		local msg1Final = msg1
		local msg2Final = msg2
		J.Game.runOnRenderThread(function()
			local WndQuest = J.WndQuest
			local wnd = Class.make(WndQuest, self, msg1Final)
			wnd.hide = function(w: any)
				WndQuest.hide(w)

				q.given = true
				q.completed = false
				local pick = if Quest.pickaxe ~= nil then Quest.pickaxe else Class.make(J.Pickaxe)
				if pick:doPickUp(Dungeon.hero) then
					J.GLog.i(Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", pick:name())))
				else
					Dungeon.level:drop(pick, Dungeon.hero.pos).sprite:drop()
				end
				Quest.pickaxe = nil

				if msg2Final ~= "" then
					J.GameScene.show(Class.make(WndQuest, self, msg2Final))
				end
			end
			J.GameScene.show(wnd)
		end)
	elseif not q.completed then
		local msg = Messages.get(self, "reminder") .. "\n\n"
		if q.type == Quest.CRYSTAL then
			msg ..= Messages.get(Blacksmith, "reminder_crystal")
		elseif q.type == Quest.GNOLL then
			msg ..= Messages.get(Blacksmith, "reminder_gnoll")
		elseif q.type == Quest.FUNGI then
			msg ..= Messages.get(Blacksmith, "reminder_fungi")
		end
		self:tell(msg)
	elseif Quest.rewardsAvailable() then
		J.Game.runOnRenderThread(function()
			local WndBlacksmith = J.WndBlacksmith
			--in case game was closed during smith reward selection
			if Quest.smithRewards ~= nil and Quest.smiths > 0 then
				J.GameScene.show(Class.make(WndBlacksmith.WndSmith, self, Dungeon.hero))
			else
				J.GameScene.show(Class.make(WndBlacksmith, self, Dungeon.hero))
			end
		end)
	else
		self:tell(Messages.get(self, "get_lost"))
	end

	return true
end

function Blacksmith:tell(text: string)
	J.Game.runOnRenderThread(function()
		J.GameScene.show(Class.make(J.WndQuest, self, text))
	end)
end

function Blacksmith:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function Blacksmith:damage(_dmg: number, _src: any)
	--do nothing
end

function Blacksmith:add(_buff: any): boolean
	return false
end

function Blacksmith:reset(): boolean
	return true
end

-- ---------------- Quest ----------------

function Quest.reset()
	q.type = 0

	q.spawned = false
	q.given = false
	q.started = false
	q.bossBeaten = false
	q.completed = false

	Quest.favor = 0
	Quest.pickaxe = Class.make(J.Pickaxe):identify(false)
	Quest.freePickaxe = false
	Quest.reforges = 0
	Quest.hardens = 0
	Quest.upgrades = 0
	Quest.smiths = 0

	Quest.smithRewards = nil
	Quest.smithEnchant = nil
	Quest.smithGlyph = nil
end

local NODE = "blacksmith"

local TYPE = "type"
local _ALTERNATIVE = "alternative"

local SPAWNED = "spawned"
local GIVEN = "given"
local STARTED = "started"
local BOSS_BEATEN = "boss_beaten"
local COMPLETED = "completed"

local FAVOR = "favor"
local PICKAXE = "pickaxe"
local FREE_PICKAXE = "free_pickaxe"
local REFORGES = "reforges"
local HARDENS = "hardens"
local UPGRADES = "upgrades"
local SMITHS = "smiths"
local SMITH_REWARDS = "smith_rewards"
local ENCHANT = "enchant"
local GLYPH = "glyph"

function Quest.storeInBundle(bundle: any)
	local node = Class.make(J.Bundle)

	node:put(SPAWNED, q.spawned)

	if q.spawned then
		node:put(TYPE, q.type)

		node:put(GIVEN, q.given)
		node:put(STARTED, q.started)
		node:put(BOSS_BEATEN, q.bossBeaten)
		node:put(COMPLETED, q.completed)

		node:put(FAVOR, Quest.favor)
		if Quest.pickaxe ~= nil then
			node:put(PICKAXE, Quest.pickaxe)
		end
		node:put(FREE_PICKAXE, Quest.freePickaxe)
		node:put(REFORGES, Quest.reforges)
		node:put(HARDENS, Quest.hardens)
		node:put(UPGRADES, Quest.upgrades)
		node:put(SMITHS, Quest.smiths)

		if Quest.smithRewards ~= nil then
			node:put(SMITH_REWARDS, Quest.smithRewards)
			if Quest.smithEnchant ~= nil then
				node:put(ENCHANT, Quest.smithEnchant)
				node:put(GLYPH, Quest.smithGlyph)
			end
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
		q.started = node:getBoolean(STARTED)
		q.bossBeaten = node:getBoolean(BOSS_BEATEN)
		q.completed = node:getBoolean(COMPLETED)

		Quest.favor = node:getInt(FAVOR)
		if node:contains(PICKAXE) then
			Quest.pickaxe = node:get(PICKAXE)
		else
			Quest.pickaxe = nil
		end
		if node:contains(FREE_PICKAXE) then
			Quest.freePickaxe = node:getBoolean(FREE_PICKAXE)
		end
		Quest.reforges = node:getInt(REFORGES)
		Quest.hardens = node:getInt(HARDENS)
		Quest.upgrades = node:getInt(UPGRADES)
		Quest.smiths = node:getInt(SMITHS)

		if node:contains(SMITH_REWARDS) then
			Quest.smithRewards = Class.make(J.ArrayList, node:getCollection(SMITH_REWARDS))
			if node:contains(ENCHANT) then
				Quest.smithEnchant = node:get(ENCHANT)
				Quest.smithGlyph = node:get(GLYPH)
			end
		else
			Quest.smithRewards = nil
		end
	else
		Quest.reset()
	end
end

function Quest.spawn(rooms: any): any
	local Dungeon = J.Dungeon
	local Random = J.Random
	if not q.spawned and Dungeon.depth > 11 and Random.Int(15 - Dungeon.depth) == 0 then
		rooms:add(Class.make(J.BlacksmithRoom))
		q.spawned = true

		--Currently cannot roll the fungi quest, as it is not fully implemented
		q.type = Random.IntRange(1, 2)

		q.given = false
		Quest.generateRewards(true)
	end
	return rooms
end

function Quest.generateRewards(useDecks: boolean)
	local Generator = J.Generator
	local Random = J.Random
	local smithRewards = Class.make(J.ArrayList)
	Quest.smithRewards = smithRewards
	smithRewards:add(Generator.randomWeapon(3, useDecks))
	smithRewards:add(Generator.randomWeapon(3, useDecks))
	local toUndo = Class.make(J.ArrayList)
	while Class.of(smithRewards:get(0)) == Class.of(smithRewards:get(1)) do
		if useDecks then
			toUndo:add(smithRewards:get(1))
		end
		smithRewards:removeAt(1)
		smithRewards:add(Generator.randomWeapon(3, useDecks))
	end
	for _, i in toUndo do
		Generator.undoDrop(i)
	end
	smithRewards:add(Generator.randomMissile(3, useDecks))
	smithRewards:add(Generator.randomArmor(3))

	--30%:+0, 45%:+1, 20%:+2, 5%:+3
	local rewardLevel
	local itemLevelRoll = Random.Float()
	if itemLevelRoll < f32(0.3) then
		rewardLevel = 0
	elseif itemLevelRoll < f32(0.75) then
		rewardLevel = 1
	elseif itemLevelRoll < f32(0.95) then
		rewardLevel = 2
	else
		rewardLevel = 3
	end

	local Weapon = J.Weapon
	local Armor = J.Armor
	for _, i in smithRewards do
		i:level(rewardLevel)
		if Class.isA(i, Weapon) then
			i:enchant(nil)
		elseif Class.isA(i, Armor) then
			i:inscribe(nil)
		end
		i.cursed = false
	end

	-- 30% base chance to be enchanted, stored separately so status isn't revealed early
	--we generate first so that the outcome doesn't affect the number of RNG rolls
	Quest.smithEnchant = Weapon.Enchantment.random()
	Quest.smithGlyph = Armor.Glyph.random()

	local enchantRoll = Random.Float()
	if enchantRoll > f32(f32(0.3) * J.ParchmentScrap.enchantChanceMultiplier()) then
		Quest.smithEnchant = nil
		Quest.smithGlyph = nil
	end
end

function Quest.Type(): number
	return q.type
end

function Quest.given(): boolean
	return q.given
end

function Quest.started(): boolean
	return q.started
end

function Quest.start()
	q.started = true
end

function Quest.beatBoss(): boolean
	q.bossBeaten = true
	return true
end

function Quest.bossBeaten(): boolean
	return q.bossBeaten
end

function Quest.completed(): boolean
	return q.given and q.completed
end

function Quest.complete()
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	q.completed = true

	Quest.favor = 0
	local gold = hero.belongings:getItem(J.DarkGold)
	if gold ~= nil then
		Quest.favor += math.min(2000, gold:quantity() * 50)
		gold:detachAll(hero.belongings.backpack)
	end

	local pick = hero.belongings:getItem(J.Pickaxe)
	if pick:isEquipped(hero) then
		local wasCursed = pick.cursed
		pick.cursed = false --so that it can always be removed
		pick:doUnequip(hero, false)
		pick.cursed = wasCursed
	end
	pick:detach(hero.belongings.backpack)
	Quest.pickaxe = pick

	if q.bossBeaten then
		Quest.favor += 1000
	end

	J.Statistics.questScores[2] += Quest.favor

	if Quest.favor >= 2500 then
		Quest.freePickaxe = true
	end
end

function Quest.rewardsAvailable(): boolean
	return Quest.favor > 0
		or (Quest.smithRewards ~= nil and Quest.smiths > 0)
		or (Quest.pickaxe ~= nil and Quest.freePickaxe)
end

return Blacksmith
