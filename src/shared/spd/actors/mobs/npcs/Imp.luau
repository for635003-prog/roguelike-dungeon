-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/Imp.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The ambitious imp and its quest (`Imp.Quest`, a static nested class: its private statics are
-- locals here, its public ones fields of Imp.Quest, as Ghost's). The anonymous WndQuest of the
-- quest's start is a WndQuest with its hide assigned.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NPC = J.NPC
local Imp = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Imp", NPC)

local Quest = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.Imp$Quest")
Imp.Quest = Quest

-- Quest's private statics
local q = {
	spawned = false,

	--variables exclusive to old, pre-4.0.0 Imp quest
	oldQuest = false,
	alternative = false, --true= golems, false = monks

	--variables shared by both quests
	given = false,
	completed = false,

	score = 0, --Not the score used in rankings! This score has no penalty applied
}

Quest.reward = nil :: any --just used to hold the reward if her's inventory is full in new version

--variables exclusive to new quest
Quest.rewardOptions = nil :: any
Quest.hazardFreebies = 0 --player gets two free hits from hazards before they start penalizing score
Quest.mirrorUsed = false

-- Quest's static initializer: J runs the module's, which is Imp's
function Imp.__clinit()
	Quest.rewardOptions = Class.make(J.ArrayList)
end

function Imp:init()
	NPC.init(self)
	self.spriteClass = J.ImpSprite

	self._properties:add(J.Char.Property.IMMOVABLE)

	self.seenBefore = false
end

function Imp:landmark(): any
	return if Quest.isCompleted() then nil else J.Notes.Landmark.IMP
end

function Imp:act(): boolean
	local Dungeon = J.Dungeon
	if Dungeon.hero:buff(J.AscensionChallenge) ~= nil then
		self:die(nil)
		return true
	end

	--extra logic in case imp is holding the quest reward
	if Quest.isCompleted() and Quest.reward ~= nil then
		Dungeon.level:drop(Quest.reward, self.pos)
		self:throwItems()
		Quest.reward = nil
	end

	if
		Quest.isCompleted()
		and q.score >= 1000
		and self.fieldOfView ~= nil
		and not self.fieldOfView[Dungeon.hero.pos]
	then
		self:flee()
	elseif not q.given and Dungeon.level.visited[self.pos] then
		if not self.seenBefore and Dungeon.level.heroFOV[self.pos] then
			local Messages = J.Messages
			self:yell(Messages.get(self, "hey", Messages.titleCase(Dungeon.hero:name())))
			self.seenBefore = true
		end
	else
		self.seenBefore = false
	end

	return NPC.act(self)
end

function Imp:defenseSkill(_enemy: any): number
	return J.Char.INFINITE_EVASION
end

function Imp:damage(_dmg: number, _src: any)
	--do nothing
end

function Imp:add(_buff: any): boolean
	return false
end

function Imp:reset(): boolean
	return true
end

function Imp:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local Messages = J.Messages

	self.sprite:turnTo(self.pos, Dungeon.hero.pos)

	if c ~= Dungeon.hero then
		return true
	end

	--pre v4.4.0 logic
	if q.oldQuest then
		if q.given then
			local tokens = Dungeon.hero.belongings:getItem(J.DwarfToken)
			if tokens ~= nil and (tokens:quantity() >= 5 or (not q.alternative and tokens:quantity() >= 4)) then
				J.Game.runOnRenderThread(function()
					J.GameScene.show(Class.make(J.WndImpOld, self, tokens))
				end)
			else
				self:tell(
					if q.alternative
						then Messages.get(self, "old_monks_2", Messages.titleCase(Dungeon.hero:name()))
						else Messages.get(self, "old_golems_2", Messages.titleCase(Dungeon.hero:name()))
				)
			end
		else
			self:tell(
				Messages.get(self, "old_intro")
					.. "\n\n"
					.. (
						if q.alternative
							then Messages.get(self, "old_monks_1", Messages.titleCase(Dungeon.hero:name()))
							else Messages.get(self, "old_golems_1", Messages.titleCase(Dungeon.hero:name()))
					)
			)
			q.given = true
			q.completed = false
		end
	else
		if not Quest.given() then
			J.Game.runOnRenderThread(function()
				local WndQuest = J.WndQuest
				local wnd = Class.make(WndQuest, self, Messages.get(self, "quest_intro_1"))
				wnd.hide = function(w: any)
					WndQuest.hide(w)

					q.given = true
					q.completed = false

					self:tell(Messages.get(self, "quest_intro_2"))
				end
				J.GameScene.show(wnd)
			end)
		elseif not Quest.isCompleted() then
			self:tell(Messages.get(self, "quest_in_progress"))
		else
			if q.score < 1000 then
				self:tell(Messages.get(self, "quest_completed_bad"))
			elseif q.score < 4000 then
				self:tell(Messages.get(self, "quest_completed_good"))
			else
				self:tell(Messages.get(self, "quest_completed_great"))
			end
		end
	end

	return true
end

function Imp:tell(text: string)
	J.Game.runOnRenderThread(function()
		J.GameScene.show(Class.make(J.WndQuest, self, text))
	end)
end

function Imp:flee()
	local Messages = J.Messages
	self:yell(Messages.get(self, "cya", Messages.titleCase(J.Dungeon.hero:name())))

	self:destroy()
	self.sprite:die()
end

-- ---------------- Quest ----------------

function Quest.reset()
	q.spawned = false
	q.given = false
	q.completed = false

	Quest.reward = nil
	Quest.hazardFreebies = 2
	Quest.mirrorUsed = false
	q.score = 0
end

local NODE = "demon"

local SPAWNED = "spawned"

local OLD_QUEST = "old_quest"
local ALTERNATIVE = "alternative"
local REWARD = "reward"

local GIVEN = "given"
local COMPLETED = "completed"

local HAZRD_FREEBIES = "hazard_freebies"
local SCORE = "score"
local REWARD_OPTIONS = "reward_options"
local MIRROR_USED = "mirror_used"

function Quest.storeInBundle(bundle: any)
	local node = Class.make(J.Bundle)

	node:put(SPAWNED, q.spawned)

	if q.spawned then
		node:put(OLD_QUEST, q.oldQuest)
		node:put(ALTERNATIVE, q.alternative)

		node:put(GIVEN, q.given)
		node:put(COMPLETED, q.completed)
		node:put(REWARD, Quest.reward)

		node:put(HAZRD_FREEBIES, Quest.hazardFreebies)
		node:put(SCORE, q.score)
		node:put(REWARD_OPTIONS, Quest.rewardOptions)
		node:put(MIRROR_USED, Quest.mirrorUsed)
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
		if node:contains(OLD_QUEST) then
			q.oldQuest = node:getBoolean(OLD_QUEST)
		else
			q.oldQuest = true
		end
		if q.oldQuest then
			q.alternative = node:getBoolean(ALTERNATIVE)
			q.score = 0
			Quest.rewardOptions:clear()
			Quest.mirrorUsed = false
		else
			q.alternative = false
			Quest.hazardFreebies = node:getInt(HAZRD_FREEBIES)
			Quest.mirrorUsed = node:getBoolean(MIRROR_USED)
			q.score = node:getInt(SCORE)
			Quest.rewardOptions = Class.make(J.ArrayList, node:getCollection(REWARD_OPTIONS))
		end

		Quest.reward = node:get(REWARD)

		q.given = node:getBoolean(GIVEN)
		q.completed = node:getBoolean(COMPLETED)
	end
end

function Quest.spawn(rooms: any): any
	local Dungeon = J.Dungeon
	local Random = J.Random
	if not q.spawned and Dungeon.depth > 16 and Random.Int(20 - Dungeon.depth) == 0 then
		rooms:add(Class.make(J.AmbitiousImpRoom))
		q.spawned = true

		q.oldQuest = false
		Quest.reward = nil
		q.score = 0

		q.given = false
		Quest.mirrorUsed = false

		local Generator = J.Generator
		local Category = Generator.Category
		local rewardOptions = Quest.rewardOptions
		rewardOptions:clear()
		local artif = Generator.randomArtifact()
		--generate a ring instead
		if artif ~= nil then
			artif:identify(false):transferUpgrade(5)
		else
			artif = Generator.random(Category.RING)
			--we delay the ID on rings until the boss is defeated
			artif:level(Random.IntRange(2, 4))
		end
		rewardOptions:add(artif)

		local ring
		repeat
			ring = Generator.random(Category.RING)
		until Class.of(ring) ~= Class.of(artif) --rare cases of the same kind of ring twice
		--we delay the ID on rings until the boss is defeated
		ring:level(Random.IntRange(2, 4))
		rewardOptions:add(ring)

		if Random.Int(2) == 0 then
			rewardOptions:add(Generator.random(Category.WEP_T5):enchant():identify(false):level(Random.IntRange(2, 4)))
			rewardOptions:add(Generator.random(Category.MIS_T4):enchant():identify(false):level(Random.IntRange(3, 5)))
		else
			rewardOptions:add(Generator.random(Category.MIS_T5):enchant():identify(false):level(Random.IntRange(2, 4)))
			rewardOptions:add(Generator.random(Category.WEP_T4):enchant():identify(false):level(Random.IntRange(3, 5)))
		end
		rewardOptions:add(Class.make(J.PlateArmor):inscribe():identify(false):level(Random.IntRange(2, 4)))
		local w = Generator.random(Category.WAND)
		w:identify(false):level(Random.IntRange(2, 4))
		w.curCharges = w.maxCharges
		rewardOptions:add(w)

		for _, i in rewardOptions do
			i.cursed = false
		end
	end

	return rooms
end

function Quest.given(): boolean
	return q.given
end

function Quest.isOld(): boolean
	return q.oldQuest
end

function Quest.oldProcess(mob: any)
	local Dungeon = J.Dungeon
	if q.spawned and q.oldQuest and q.given and not q.completed and Dungeon.depth ~= 20 then
		if (q.alternative and Class.isA(mob, J.Monk)) or (not q.alternative and Class.isA(mob, J.Golem)) then
			Dungeon.level:drop(Class.make(J.DwarfToken), mob.pos).sprite:drop()
		end
	end
end

function Quest.oldComplete()
	Quest.reward = nil
	q.completed = true

	J.Statistics.questScores[3] = 4000
	J.Notes.remove(J.Notes.Landmark.IMP)
end

function Quest.complete(score: number)
	q.completed = true

	q.score = score
	J.Statistics.questScores[3] += score
	J.Notes.remove(J.Notes.Landmark.IMP)
end

function Quest.isCompleted(): boolean
	return q.spawned and q.completed
end

function Quest.earnedShop(): boolean
	return q.completed and (q.oldQuest or q.score >= 1000)
end

return Imp
