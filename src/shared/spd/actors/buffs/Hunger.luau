-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Hunger.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Floats are rounded to float32 at every step, as the original's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local Hunger = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hunger", Buff)
Class.implements(Hunger, J.Hero.Doom)

Hunger.HUNGRY = 300
Hunger.STARVING = 450

local LEVEL = "level"
local PARTIALDAMAGE = "partialDamage"

function Hunger:init()
	Buff.init(self)
	self.level = 0
	self.partialDamage = 0
end

function Hunger:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEVEL, self.level)
	bundle:put(PARTIALDAMAGE, self.partialDamage)
end

function Hunger:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.level = bundle:getFloat(LEVEL)
	self.partialDamage = bundle:getFloat(PARTIALDAMAGE)
end

function Hunger:act(): boolean
	local Dungeon = J.Dungeon
	local target = self.target

	if
		Dungeon.level.locked
		or target:buff(J.WellFed) ~= nil
		or J.SPDSettings.intro()
		or target:buff(J.ScrollOfChallenge.ChallengeArena) ~= nil
	then
		self:spend(J.Actor.TICK)
		return true
	end

	if target:isAlive() and Class.isA(target, J.Hero) then
		local hero = target

		if self:isStarving() then
			self.partialDamage = f32(self.partialDamage + f32(target.HT / 1000))

			if self.partialDamage > 1 then
				target:damage(Jm.toInt(self.partialDamage), self)
				self.partialDamage = f32(self.partialDamage - Jm.toInt(self.partialDamage))
			end
		else
			local hungerDelay = 1
			if target:buff(J.Shadows) ~= nil then
				hungerDelay = f32(hungerDelay * 1.5)
			end
			hungerDelay = f32(hungerDelay / J.SaltCube.hungerGainMultiplier())

			local newLevel = f32(self.level + f32(1 / hungerDelay))
			if newLevel >= Hunger.STARVING then
				J.GLog.n(J.Messages.get(self, "onstarving"))
				hero:damage(1, self)

				hero:interrupt()
				newLevel = Hunger.STARVING
			elseif newLevel >= Hunger.HUNGRY and self.level < Hunger.HUNGRY then
				J.GLog.w(J.Messages.get(self, "onhungry"))

				local Document = J.Document
				if not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_FOOD) then
					J.GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_FOOD)
				end
			end
			self.level = newLevel
		end

		self:spend(J.Actor.TICK)
	else
		self:diactivate()
	end

	return true
end

function Hunger:satisfy(energy: number)
	self:affectHunger(energy, false)
end

-- affectHunger(energy), or affectHunger(energy, overrideLimits)
function Hunger:affectHunger(energy: number, overrideLimits: boolean?)
	local target = self.target
	local wellFed = target:buff(J.WellFed)
	if energy < 0 and wellFed ~= nil then
		wellFed.left = Jm.toInt(f32(wellFed.left + energy))
		J.BuffIndicator.refreshHero()
		return
	end

	local oldLevel = self.level

	self.level = f32(self.level - energy)
	if self.level < 0 and not overrideLimits then
		self.level = 0
	elseif self.level > Hunger.STARVING then
		local excess = f32(self.level - Hunger.STARVING)
		self.level = Hunger.STARVING
		self.partialDamage = f32(self.partialDamage + f32(excess * f32(target.HT / 1000)))
		if self.partialDamage > 1 then
			target:damage(Jm.toInt(self.partialDamage), self)
			self.partialDamage = f32(self.partialDamage - Jm.toInt(self.partialDamage))
		end
	end

	if oldLevel < Hunger.HUNGRY and self.level >= Hunger.HUNGRY then
		J.GLog.w(J.Messages.get(self, "onhungry"))
	elseif oldLevel < Hunger.STARVING and self.level >= Hunger.STARVING then
		J.GLog.n(J.Messages.get(self, "onstarving"))
		target:damage(1, self)
	end

	J.BuffIndicator.refreshHero()
end

function Hunger:isStarving(): boolean
	return self.level >= Hunger.STARVING
end

function Hunger:hunger(): number
	return Jm.toInt(math.ceil(self.level))
end

function Hunger:icon(): number
	local BuffIndicator = J.BuffIndicator
	if self.level < Hunger.HUNGRY then
		return BuffIndicator.NONE
	elseif self.level < Hunger.STARVING then
		return BuffIndicator.HUNGER
	else
		return BuffIndicator.STARVATION
	end
end

function Hunger:name(): string
	if self.level < Hunger.STARVING then
		return J.Messages.get(self, "hungry")
	else
		return J.Messages.get(self, "starving")
	end
end

function Hunger:desc(): string
	local result
	if self.level < Hunger.STARVING then
		result = J.Messages.get(self, "desc_intro_hungry")
	else
		result = J.Messages.get(self, "desc_intro_starving")
	end

	result ..= J.Messages.get(self, "desc")

	return result
end

function Hunger:onDeath()
	J.Badges.validateDeathFromHunger()

	J.Dungeon.fail(self)
	J.GLog.n(J.Messages.get(self, "ondeath"))
end

return Hunger
