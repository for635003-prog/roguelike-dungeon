-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/CloakOfShadows.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- cloakRecharge and cloakStealth are non-static inner classes (Artifact.ArtifactBuff); the cloak
-- saves its active cloakStealth itself, as the original does.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Artifact = J.Artifact
local CloakOfShadows = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.CloakOfShadows", Artifact)

CloakOfShadows.AC_STEALTH = "STEALTH"

function CloakOfShadows:init()
	Artifact.init(self)
	self._image = J.ItemSpriteSheet.ARTIFACT_CLOAK

	self.exp = 0
	self.levelCap = 10

	self._charge = math.min(self:level() + 3, 10)
	self.partialCharge = 0
	self.chargeCap = math.min(self:level() + 3, 10)

	self._defaultAction = CloakOfShadows.AC_STEALTH

	self.unique = true
	self.bones = false
end

function CloakOfShadows:actions(hero: any): any
	local actions = Artifact.actions(self, hero)
	if
		(self:isEquipped(hero) or hero:hasTalent(J.Talent.LIGHT_CLOAK))
		and not self.cursed
		and hero:buff(J.MagicImmune) == nil
		and (self._charge > 0 or self._activeBuff ~= nil)
	then
		actions:add(CloakOfShadows.AC_STEALTH)
	end
	return actions
end

function CloakOfShadows:execute(hero: any, action: string?)
	if action == nil then
		Artifact.execute(self, hero)
		return
	end
	Artifact.execute(self, hero, action)

	if hero:buff(J.MagicImmune) ~= nil then
		return
	end

	if action == CloakOfShadows.AC_STEALTH then
		local GLog = J.GLog
		local Messages = J.Messages
		if self._activeBuff == nil then
			if not self:isEquipped(hero) and not hero:hasTalent(J.Talent.LIGHT_CLOAK) then
				GLog.i(Messages.get(Artifact, "need_to_equip"))
			elseif self.cursed then
				GLog.i(Messages.get(self, "cursed"))
			elseif self._charge <= 0 then
				GLog.i(Messages.get(self, "no_charge"))
			else
				hero:spend(1)
				hero:busy()
				J.Sample.INSTANCE:play(J.Assets.Sounds.MELD)
				self._activeBuff = self:activeBuff()
				self._activeBuff:attachTo(hero)
				J.Talent.onArtifactUsed(J.Dungeon.hero)
				hero.sprite:operate(hero.pos)
			end
		else
			self._activeBuff:detach()
			self._activeBuff = nil
			if hero.invisible <= 0 and hero:buff(J.Preparation) ~= nil then
				hero:buff(J.Preparation):detach()
			end
			hero.sprite:operate(hero.pos)
		end
	end
end

function CloakOfShadows:activate(ch: any)
	Artifact.activate(self, ch)
	if self._activeBuff ~= nil and self._activeBuff.target == nil then
		self._activeBuff:attachTo(ch)
	end
end

function CloakOfShadows:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if Artifact.doUnequip(self, hero, collect, single) then
		if not collect or not hero:hasTalent(J.Talent.LIGHT_CLOAK) then
			if self._activeBuff ~= nil then
				self._activeBuff:detach()
				self._activeBuff = nil
			end
		else
			self:activate(hero)
		end

		return true
	else
		return false
	end
end

function CloakOfShadows:collect(container: any?): boolean
	if container == nil then
		container = J.Dungeon.hero.belongings.backpack
	end
	if Artifact.collect(self, container) then
		if
			Class.isA(container.owner, J.Hero)
			and self._passiveBuff == nil
			and container.owner:hasTalent(J.Talent.LIGHT_CLOAK)
		then
			self:activate(container.owner)
		end
		return true
	else
		return false
	end
end

function CloakOfShadows:onDetach()
	if self._passiveBuff ~= nil then
		self._passiveBuff:detach()
		self._passiveBuff = nil
	end
	if self._activeBuff ~= nil and not self:isEquipped(self._activeBuff.target) then
		self._activeBuff:detach()
		self._activeBuff = nil
	end
end

function CloakOfShadows:passiveBuff(): any
	return Class.make(CloakOfShadows.cloakRecharge, self)
end

function CloakOfShadows:activeBuff(): any
	return Class.make(CloakOfShadows.cloakStealth, self)
end

function CloakOfShadows:charge(target: any, amount: number)
	if self.cursed or target:buff(J.MagicImmune) ~= nil then
		return
	end

	if self._charge < self.chargeCap then
		if not self:isEquipped(target) then
			amount = f32(amount * f32(f32(f32(0.75) * target:pointsInTalent(J.Talent.LIGHT_CLOAK)) / 3))
		end
		self.partialCharge = f32(self.partialCharge + f32(f32(0.25) * amount))
		while self.partialCharge >= 1 do
			self._charge += 1
			self.partialCharge = f32(self.partialCharge - 1)
		end
		if self._charge >= self.chargeCap then
			self.partialCharge = 0
			self._charge = self.chargeCap
		end
		J.Item.updateQuickslot()
	end
end

function CloakOfShadows:directCharge(amount: number)
	self._charge = math.min(self._charge + amount, self.chargeCap)
	J.Item.updateQuickslot()
end

function CloakOfShadows:upgrade(n: any?): any
	if n == nil then
		self.chargeCap = math.min(self.chargeCap + 1, 10)
	end
	return Artifact.upgrade(self, n)
end

local BUFF = "buff"

function CloakOfShadows:storeInBundle(bundle: any)
	Artifact.storeInBundle(self, bundle)
	if self._activeBuff ~= nil then
		bundle:put(BUFF, self._activeBuff)
	end
end

function CloakOfShadows:restoreFromBundle(bundle: any)
	Artifact.restoreFromBundle(self, bundle)
	if bundle:contains(BUFF) then
		self._activeBuff = Class.make(CloakOfShadows.cloakStealth, self)
		self._activeBuff:restoreFromBundle(bundle:getBundle(BUFF))
	end
end

function CloakOfShadows:value(): number
	return 0
end

-- ---------- cloakRecharge ----------

local ArtifactBuff = Artifact.ArtifactBuff
local cloakRecharge = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.CloakOfShadows$cloakRecharge", ArtifactBuff)
)
CloakOfShadows.cloakRecharge = cloakRecharge

function cloakRecharge:act(): boolean
	local cloak = self._artifact
	local Dungeon = J.Dungeon
	if cloak._charge < cloak.chargeCap and not cloak.cursed and self.target:buff(J.MagicImmune) == nil then
		if cloak._activeBuff == nil and J.Regeneration.regenOn() then
			local missing = f32(cloak.chargeCap - cloak._charge)
			if cloak:level() > 7 then
				missing = f32(missing + f32((5 * (cloak:level() - 7)) / 3))
			end
			local turnsToCharge = f32(45 - missing)
			turnsToCharge = f32(turnsToCharge / Artifact.rechargeSpeedMultiplier(self.target))
			local chargeToGain = f32(1 / turnsToCharge)
			if not cloak:isEquipped(Dungeon.hero) then
				chargeToGain =
					f32(chargeToGain * f32(f32(f32(0.75) * Dungeon.hero:pointsInTalent(J.Talent.LIGHT_CLOAK)) / 3))
			end
			cloak.partialCharge = f32(cloak.partialCharge + chargeToGain)
		end

		while cloak.partialCharge >= 1 do
			cloak._charge += 1
			cloak.partialCharge = f32(cloak.partialCharge - 1)
			if cloak._charge == cloak.chargeCap then
				cloak.partialCharge = 0
			end
		end
	else
		cloak.partialCharge = 0
	end

	if cloak.cooldown > 0 then
		cloak.cooldown -= 1
	end

	J.Item.updateQuickslot()

	self:spend(J.Actor.TICK)

	return true
end

-- ---------- cloakStealth ----------

local cloakStealth = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.CloakOfShadows$cloakStealth", ArtifactBuff)
)
CloakOfShadows.cloakStealth = cloakStealth

function cloakStealth:init(artifact: any)
	ArtifactBuff.init(self, artifact)
	self.type = J.Buff.buffType.POSITIVE

	self.turnsToCost = 0
end

function cloakStealth:icon(): number
	return J.BuffIndicator.INVISIBLE
end

function cloakStealth:tintIcon(icon: any)
	icon:brightness(f32(0.6))
end

function cloakStealth:iconFadePercent(): number
	return f32(f32(4 - self.turnsToCost) / 4)
end

function cloakStealth:iconTextDisplay(): string
	return tostring(self.turnsToCost)
end

function cloakStealth:desc(): string
	return J.Messages.get(self, "desc", self.turnsToCost)
end

function cloakStealth:attachTo(target: any): boolean
	if ArtifactBuff.attachTo(self, target) then
		target.invisible += 1
		local Hero = J.Hero
		if Class.isA(target, Hero) and target.subClass == J.HeroSubClass.ASSASSIN then
			J.Buff.affect(target, J.Preparation)
		end
		if Class.isA(target, Hero) and target:hasTalent(J.Talent.PROTECTIVE_SHADOWS) then
			J.Buff.affect(target, J.Talent.ProtectiveShadowsTracker)
		end
		return true
	else
		return false
	end
end

function cloakStealth:act(): boolean
	local cloak = self._artifact
	self.turnsToCost -= 1

	if self.turnsToCost <= 0 then
		cloak._charge -= 1
		if cloak._charge < 0 then
			cloak._charge = 0
			self:detach()
			J.GLog.w(J.Messages.get(self, "no_charge"))
			self.target:interrupt()
		else
			--target hero level is 1 + 2*cloak level
			local lvlDiffFromTarget = self.target.lvl - (1 + cloak:level() * 2)
			--plus an extra one for each level after 6
			if cloak:level() >= 7 then
				lvlDiffFromTarget -= cloak:level() - 6
			end
			if lvlDiffFromTarget >= 0 then
				cloak.exp += Jm.round(10 * f32(1.1) ^ lvlDiffFromTarget)
			else
				cloak.exp += Jm.round(10 * f32(0.75) ^ -lvlDiffFromTarget)
			end

			if cloak.exp >= (cloak:level() + 1) * 50 and cloak:level() < cloak.levelCap then
				cloak:upgrade()
				J.Catalog.countUse(CloakOfShadows)
				cloak.exp -= cloak:level() * 50
				J.GLog.p(J.Messages.get(self, "levelup"))
			end
			self.turnsToCost = 4
		end
		J.Item.updateQuickslot()
	end

	self:spend(J.Actor.TICK)

	return true
end

function cloakStealth:dispel()
	local cloak = self._artifact
	if self.turnsToCost <= 0 and cloak._charge > 0 then
		cloak._charge -= 1
	end
	J.Item.updateQuickslot()
	self:detach()
end

function cloakStealth:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.INVISIBLE)
	elseif self.target.invisible == 0 then
		self.target.sprite:remove(State.INVISIBLE)
	end
end

function cloakStealth:detach()
	self._artifact._activeBuff = nil

	if self.target.invisible > 0 then
		self.target.invisible -= 1
	end

	J.Item.updateQuickslot()
	ArtifactBuff.detach(self)
end

local TURNSTOCOST = "turnsToCost"

function cloakStealth:storeInBundle(bundle: any)
	ArtifactBuff.storeInBundle(self, bundle)

	bundle:put(TURNSTOCOST, self.turnsToCost)
end

function cloakStealth:restoreFromBundle(bundle: any)
	ArtifactBuff.restoreFromBundle(self, bundle)

	self.turnsToCost = bundle:getInt(TURNSTOCOST)
end

return CloakOfShadows
