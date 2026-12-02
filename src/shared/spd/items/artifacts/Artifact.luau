-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/artifacts/Artifact.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `charge`, `passiveBuff` and `activeBuff` share their names with methods, so the
-- fields are `_charge`, `_passiveBuff` and `_activeBuff` (docs/PORTING.md section 3).
--
-- ArtifactBuff is a non-static inner class: it holds its artifact as `_artifact` (Java's
-- `Artifact.this`, which for the buffs nested in an artifact is that artifact) and is never saved
-- in a collection (Class.inner). Every artifact's buff extends it and is marked the same way.
--
-- The helpers below are shared by the artifacts: `showOptions` (a WndOptions with the methods of
-- its anonymous subclass) and `newItemSelector` (a WndBag.ItemSelector with its methods).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local KindofMisc = J.KindofMisc
local Artifact = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact", KindofMisc)

-- `GameScene.show(new WndOptions(icon, title, message, options...){ methods })`: the window made
-- with Class.makeWith, so its constructor reaches the anonymous subclass's hasIcon, getIcon and
-- enabled
function Artifact.showOptions(methods: { [string]: any }, icon: any, title: string, message: string, ...: string)
	-- the methods are on the window before its constructor calls hasIcon, getIcon and enabled
	local wnd = Class.makeWith(J.WndOptions, methods, icon, title, message, ...)
	J.GameScene.show(wnd)
end

-- `new WndBag.ItemSelector(){ methods }`: an instance of the class with `methods` assigned
function Artifact.newItemSelector(methods: { [string]: any }): any
	local WndBag = J.WndBag
	local selector = Class.make(WndBag.ItemSelector)
	for k, v in methods do
		selector[k] = v
	end
	return selector
end

function Artifact:init()
	KindofMisc.init(self)

	self._passiveBuff = nil
	self._activeBuff = nil

	--level is used internally to track upgrades to artifacts, size/logic varies per artifact.
	--already inherited from item superclass
	--exp is used to count progress towards levels for some artifacts
	self.exp = 0
	--levelCap is the artifact's maximum level
	self.levelCap = 0

	--the current artifact charge
	self._charge = 0
	--the build towards next charge, usually rolls over at 1.
	--better to keep charge as an int and use a separate float than casting.
	self.partialCharge = 0
	--the maximum charge, varies per artifact, not all artifacts use this.
	self.chargeCap = 0

	--used by some artifacts to keep track of duration of effects or cooldowns to use.
	self.cooldown = 0
end

function Artifact:doEquip(hero: any): boolean
	local GLog = J.GLog
	local Messages = J.Messages
	local b = hero.belongings
	if
		(b._artifact ~= nil and Class.of(b._artifact) == Class.of(self))
		or (b._misc ~= nil and Class.of(b._misc) == Class.of(self))
	then
		GLog.w(Messages.get(Artifact, "cannot_wear_two"))
		return false
	else
		--standard artifacts cannot be used inside the vault, mainly to prevent exploits with temp vault inventory
		if Class.isA(J.Dungeon.level, J.VaultLevel) and not self.unique then
			GLog.w(Messages.get(Artifact, "cannot_wear_vault"))
			return false
		end

		if KindofMisc.doEquip(self, hero) then
			self:identify()
			return true
		else
			return false
		end
	end
end

function Artifact:activate(ch: any)
	if self._passiveBuff ~= nil then
		if self._passiveBuff.target ~= nil then
			self._passiveBuff:detach()
		end
		self._passiveBuff = nil
	end
	self._passiveBuff = self:passiveBuff()
	self._passiveBuff:attachTo(ch)
end

function Artifact:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if KindofMisc.doUnequip(self, hero, collect, single) then
		if self._passiveBuff ~= nil then
			if self._passiveBuff.target ~= nil then
				self._passiveBuff:detach()
			end
			self._passiveBuff = nil
		end

		return true
	else
		return false
	end
end

function Artifact:isUpgradable(): boolean
	return false
end

function Artifact:visiblyUpgraded(): number
	return if self.levelKnown then Jm.round(f32((self:level() * 10) / self.levelCap)) else 0
end

function Artifact:buffedVisiblyUpgraded(): number
	return self:visiblyUpgraded()
end

function Artifact:buffedLvl(): number
	--level isn't affected by buffs/debuffs
	return self:level()
end

--transfers upgrades from another artifact, transfer level will equal the displayed level
function Artifact:transferUpgrade(transferLvl: number)
	self:upgrade(Jm.round(f32((transferLvl * self.levelCap) / 10)))
end

function Artifact:resetForTrinity(visibleLevel: number)
	self:level(Jm.round(f32((visibleLevel * self.levelCap) / 10)))
	self.exp = Jm.INT_MIN --ensures no levelling
	self._charge = self.chargeCap
	self.cooldown = 0
end

function Artifact.artifactProc(target: any, _artifLevel: number, _chargesUsed: number)
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Buff = J.Buff
	local HeroClass = J.HeroClass
	local hero = Dungeon.hero

	local Illuminated = J.GuidingLight.Illuminated
	if hero.subClass == J.HeroSubClass.PRIEST and Illuminated ~= nil and target:buff(Illuminated) ~= nil then
		target:buff(Illuminated):detach()
		target:damage(5 + hero.lvl, J.GuidingLight.INSTANCE)
	end

	local ALLY = J.Char.Alignment.ALLY
	if
		target.alignment ~= ALLY
		and hero.heroClass ~= HeroClass.CLERIC
		and hero:hasTalent(Talent.SEARING_LIGHT)
		and hero:buff(Talent.SearingLightCooldown) == nil
	then
		if Illuminated ~= nil then
			Buff.affect(target, Illuminated)
		end
		Buff.affect(hero, Talent.SearingLightCooldown, 20)
	end

	if target.alignment ~= ALLY and hero.heroClass ~= HeroClass.CLERIC and hero:hasTalent(Talent.SUNRAY) then
		-- 15/25% chance
		if J.Random.Int(20) < 1 + 2 * hero:pointsInTalent(Talent.SUNRAY) then
			Buff.prolong(target, J.Blindness, 4)
		end
	end
end

function Artifact:info(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	if self.cursed and self.cursedKnown and not self:isEquipped(Dungeon.hero) then
		return KindofMisc.info(self) .. "\n\n" .. Messages.get(Artifact, "curse_known")
	elseif not self:isIdentified() and self.cursedKnown and not self:isEquipped(Dungeon.hero) then
		return KindofMisc.info(self) .. "\n\n" .. Messages.get(Artifact, "not_cursed")
	else
		return KindofMisc.info(self)
	end
end

function Artifact:status(): string?
	local Messages = J.Messages

	--if the artifact isn't IDed, or is cursed, don't display anything
	if not self:isIdentified() or self.cursed then
		return nil
	end

	--display the current cooldown
	if self.cooldown ~= 0 then
		return Messages.format("%d", self.cooldown)
	end

	--display as percent
	if self.chargeCap == 100 then
		return Messages.format("%d%%", self._charge)
	end

	--display as #/#
	if self.chargeCap > 0 then
		return Messages.format("%d/%d", self._charge, self.chargeCap)
	end

	--if there's no cap -
	--- but there is charge anyway, display that charge
	if self._charge ~= 0 then
		return Messages.format("%d", self._charge)
	end

	--otherwise, if there's no charge, return null.
	return nil
end

function Artifact:random(): any
	--always +0

	--30% chance to be cursed
	if J.Random.Float() < f32(0.3) then
		self.cursed = true
	end
	return self
end

function Artifact:value(): number
	local price = 100
	if self:level() > 0 then
		price += 20 * self:visiblyUpgraded()
	end
	if self.cursed and self.cursedKnown then
		price = Jm.idiv(price, 2)
	end
	if price < 1 then
		price = 1
	end
	return price
end

function Artifact:passiveBuff(): any
	return nil
end

function Artifact:activeBuff(): any
	return nil
end

function Artifact:charge(_target: any, _amount: number)
	--do nothing by default;
end

function Artifact.rechargeSpeedMultiplier(target: any): number
	local multiplier = 1

	multiplier = f32(multiplier * J.RingOfEnergy.rechargeSpeedMultiplier(target))

	local Hero = J.Hero
	local Talent = J.Talent
	if Class.isA(target, Hero) and target.heroClass ~= J.HeroClass.ROGUE and target:hasTalent(Talent.LIGHT_CLOAK) then
		multiplier = f32(multiplier * f32(1 + f32(f32(f32(0.2) * target:pointsInTalent(Talent.LIGHT_CLOAK)) / 3)))
	end

	return multiplier
end

-- ---------- ArtifactBuff ----------

local Buff = J.Buff
local ArtifactBuff =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.artifacts.Artifact$ArtifactBuff", Buff))
Artifact.ArtifactBuff = ArtifactBuff

-- new ArtifactBuff(), made by its artifact
function ArtifactBuff:init(artifact: any)
	Buff.init(self)
	self._artifact = artifact
end

function ArtifactBuff:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		--if we're loading in and the hero has partially spent a turn, delay for 1 turn
		if Class.isA(target, J.Hero) and J.Dungeon.hero == nil and self:cooldown() == 0 and target:cooldown() > 0 then
			self:spend(J.Actor.TICK)
		end
		return true
	end
	return false
end

function ArtifactBuff:itemLevel(): number
	return self._artifact:level()
end

function ArtifactBuff:isCursed(): boolean
	return self.target:buff(J.MagicImmune) == nil and self._artifact.cursed
end

function ArtifactBuff:charge(target: any, amount: number)
	self._artifact:charge(target, amount)
end

local EXP = "exp"
local CHARGE = "charge"
local PARTIALCHARGE = "partialcharge"

function Artifact:storeInBundle(bundle: any)
	KindofMisc.storeInBundle(self, bundle)
	bundle:put(EXP, self.exp)
	bundle:put(CHARGE, self._charge)
	bundle:put(PARTIALCHARGE, self.partialCharge)
end

function Artifact:restoreFromBundle(bundle: any)
	KindofMisc.restoreFromBundle(self, bundle)
	self.exp = bundle:getInt(EXP)
	if self.chargeCap > 0 then
		self._charge = math.min(self.chargeCap, bundle:getInt(CHARGE))
	else
		self._charge = bundle:getInt(CHARGE)
	end
	self.partialCharge = bundle:getFloat(PARTIALCHARGE)
end

return Artifact
