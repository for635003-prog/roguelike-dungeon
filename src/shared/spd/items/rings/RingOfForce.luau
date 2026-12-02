-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfForce.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private statics tier(int), min(int, float) and max(int, float) are the locals `tierOf`,
-- `forceMin` and `forceMax`: their parameters are named tier, and Luau has math.min and math.max.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfForce = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfForce", Ring)

local Force =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfForce$Force", Ring.RingBuff))
RingOfForce.Force = Force

local function spiritFormBuff(): any
	return J.SpiritForm.SpiritFormBuff
end

local function unarmedAbilityTracker(): any
	return J.MonkEnergy.MonkAbility.UnarmedAbilityTracker
end

function RingOfForce:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_FORCE
	self.buffClass = Force
end

function RingOfForce:buff(): any
	return Class.make(Force, self)
end

function RingOfForce.armedDamageBonus(ch: any, wep: any): number
	local level = Ring.getBuffedBonus(ch, Force)
	local min = level
	local max = level
	--scales from 1-1 to 1-3 bonus dmg per lvl, based on weapon tier
	-- selene: allow(if_same_then_else)
	if Class.isA(wep, J.MeleeWeapon) then
		max = Jm.toInt(f32(level * (wep.tier + 1) / 2))
	elseif Class.isA(wep, J.MissileWeapon) then
		max = Jm.toInt(f32(level * (wep.tier + 1) / 2))
	end

	local Random = J.Random
	if max >= min then
		return Random.NormalIntRange(min, max)
	else
		--cursed, negative numbers, so max is lower
		return Random.NormalIntRange(max, min)
	end
end

function RingOfForce:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if Ring.doUnequip(self, hero, collect, single) then
		local BrawlersStance = RingOfForce.BrawlersStance
		if hero:buff(BrawlersStance) ~= nil and hero:buff(Force) == nil then
			--clear brawler's stance if no ring of force is equipped
			hero:buff(BrawlersStance).active = false
		end
		return true
	else
		return false
	end
end

-- *** Weapon-like properties ***

local function tierOf(str: number): number
	local tier = math.max(1, f32((str - 8) / 2))
	--each str point after 20 is half as effective
	if tier > 6 then
		tier = f32(6 + f32(f32(tier - 6) / 2))
	end
	return tier
end

--same as equivalent tier weapon
local function forceMin(lvl: number, tier: number): number
	if lvl <= 0 then
		tier = 1 --tier is forced to 1 if cursed
	end

	return math.max(
		0,
		Jm.round(f32(
			tier --base
				+ lvl
		)) --level scaling
	)
end

--same as equivalent tier weapon
local function forceMax(lvl: number, tier: number): number
	if lvl <= 0 then
		tier = 1 --tier is forced to 1 if cursed
	end

	return math.max(
		0,
		Jm.round(f32(
			f32(5 * f32(tier + 1)) --base
				+ f32(lvl * f32(tier + 1))
		)) --level scaling
	)
end

-- Math.round(3+tier+(level*((4+2*tier)/8f))), the brawler's stance bonus
local function stanceBonus(level: number, tier: number): number
	return Jm.round(f32(f32(3 + tier) + f32(level * f32(f32(4 + f32(2 * tier)) / 8))))
end

function RingOfForce.damageRoll(hero: any): number
	--level can be 0 while still using a ring, so we specifically check for the presence of a ring of force
	local usingForce = hero:buff(Force) ~= nil
	local SpiritFormBuff = spiritFormBuff()
	if hero:buff(SpiritFormBuff) ~= nil and Class.isA(hero:buff(SpiritFormBuff):ring(), RingOfForce) then
		usingForce = true
	end
	--and ignore that presence if using monk abilities
	if hero:buff(unarmedAbilityTracker()) ~= nil then
		usingForce = false
	end
	local Hero = J.Hero
	if usingForce then
		local level = Ring.getBuffedBonus(hero, Force)
		local t = tierOf(hero:STR())
		local dmg = Hero.heroDamageIntRange(forceMin(level, t), forceMax(level, t))
		local BrawlersStance = RingOfForce.BrawlersStance
		if hero:buff(BrawlersStance) ~= nil and hero:buff(BrawlersStance).active then
			-- 3+tier base dmg, roughly +60%->45% dmg at T1->5
			-- lvl*((4+2*tier)/8) scaling, +50% dmg
			dmg += stanceBonus(level, t)
		end
		return dmg
	else
		--attack without any ring of force influence
		return Hero.heroDamageIntRange(1, math.max(hero:STR() - 8, 1))
	end
end

-- tier(Dungeon.hero != null ? Dungeon.hero.STR() : 10)
local function heroTier(): number
	local Dungeon = J.Dungeon
	return tierOf(if Dungeon.hero ~= nil then Dungeon.hero:STR() else 10)
end

function RingOfForce:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local t = heroTier()
	if self:isIdentified() then
		local level = self:soloBuffedBonus()
		--if cursed, we allow a negative to be at the start of the bonus dmg range, but use abs to prevent it at th end
		local info = Messages.get(
			self,
			"stats",
			forceMin(level, t),
			forceMax(level, t),
			level,
			math.abs(level),
			level,
			math.abs(3 * level)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			level = self:combinedBuffedBonus(Dungeon.hero)
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				forceMin(level, t),
				forceMax(level, t),
				level,
				math.abs(level),
				level,
				math.abs(3 * level)
			)
		end
		return info
	else
		return Messages.get(self, "typical_stats", forceMin(1, t), forceMax(1, t), 1, 1, 1, 3)
	end
end

-- Java's "" + int
local function istr(n: number): string
	return string.format("%d", n)
end

function RingOfForce:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	local t = heroTier()
	return istr(forceMin(level + 1, t)) .. "-" .. istr(forceMax(level + 1, t))
end

function RingOfForce:upgradeStat2(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return istr(level + 1)
		.. "-"
		.. istr(math.abs(level + 1))
		.. "/"
		.. istr(level + 1)
		.. "-"
		.. istr(3 * math.abs(level + 1))
end

function RingOfForce:upgradeStat3(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Dungeon.hero.heroClass == J.HeroClass.DUELIST then
		local t = heroTier()
		local bonus = stanceBonus(level, t)
		return istr(forceMin(level + 1, t) + bonus) .. "-" .. istr(forceMax(level + 1, t) + bonus)
	else
		return nil
	end
end

--*** Duelist logic ***

RingOfForce.AC_ABILITY = "ABILITY"

function RingOfForce:activate(ch: any)
	Ring.activate(self, ch)
	if Class.isA(ch, J.Hero) and ch.heroClass == J.HeroClass.DUELIST then
		J.Buff.affect(ch, J.MeleeWeapon.Charger)
	end
end

function RingOfForce:defaultAction(): string?
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Dungeon.hero.heroClass == J.HeroClass.DUELIST then
		return RingOfForce.AC_ABILITY
	else
		return Ring.defaultAction(self)
	end
end

function RingOfForce:actions(hero: any): any
	local actions = Ring.actions(self, hero)
	if self:isEquipped(hero) and hero.heroClass == J.HeroClass.DUELIST then
		actions:add(RingOfForce.AC_ABILITY)
	end
	return actions
end

function RingOfForce:actionName(action: string, hero: any): string
	local Messages = J.Messages
	if action == RingOfForce.AC_ABILITY then
		return Messages.upperCase(Messages.get(self, "ability_name"))
	else
		return Ring.actionName(self, action, hero)
	end
end

function RingOfForce:execute(hero: any, action: string?)
	if action == RingOfForce.AC_ABILITY then
		local BrawlersStance = RingOfForce.BrawlersStance
		if not self:isEquipped(hero) then
			J.GLog.w(J.Messages.get(J.MeleeWeapon, "ability_need_equip"))
		elseif hero:buff(BrawlersStance) ~= nil then
			if not hero:buff(BrawlersStance).active then
				hero:buff(BrawlersStance):reset()
			else
				hero:buff(BrawlersStance).active = false
			end
			J.BuffIndicator.refreshHero()
			J.AttackIndicator.updateState()
			hero.sprite:operate(hero.pos)
		else
			J.Buff.affect(hero, BrawlersStance):reset()
			J.AttackIndicator.updateState()
			hero.sprite:operate(hero.pos)
		end
	else
		Ring.execute(self, hero, action)
	end
end

function RingOfForce:info(): string
	local info = Ring.info(self)

	local Dungeon = J.Dungeon
	if
		Dungeon.hero ~= nil
		and Dungeon.hero.heroClass == J.HeroClass.DUELIST
		and (self.anonymous or self:isIdentified() or self:isEquipped(Dungeon.hero))
	then
		local Messages = J.Messages
		--0 if unidentified, solo level if unequipped, combined level if equipped
		local level = if self:isIdentified()
			then (if self:isEquipped(Dungeon.hero)
				then Ring.getBuffedBonus(Dungeon.hero, Force)
				else self:soloBuffedBonus())
			else 0
		local t = tierOf(Dungeon.hero:STR())
		local dmgBoost = stanceBonus(level, t)
		if self:isIdentified() then
			info ..= "\n\n" .. Messages.get(
				self,
				"ability_desc",
				forceMin(level, t) + dmgBoost,
				forceMax(level, t) + dmgBoost
			)
		else
			info ..= "\n\n" .. Messages.get(
				self,
				"typical_ability_desc",
				forceMin(level, t) + dmgBoost,
				forceMax(level, t) + dmgBoost
			)
		end
	end

	return info
end

function RingOfForce.fightingUnarmed(hero: any): boolean
	if hero.belongings:attackingWeapon() == nil or hero:buff(unarmedAbilityTracker()) ~= nil then
		return true
	end
	if hero.belongings.thrownWeapon ~= nil or hero.belongings.abilityWeapon ~= nil then
		return false
	end
	local stance = hero:buff(RingOfForce.BrawlersStance)
	if stance ~= nil and stance.active then
		--clear the buff if no ring of force is equipped
		if hero:buff(RingOfForce.Force) == nil then
			stance.active = false
			J.AttackIndicator.updateState()
			return false
		else
			return true
		end
	end
	return false
end

function RingOfForce.unarmedGetsWeaponEnchantment(hero: any): boolean
	if hero.belongings:attackingWeapon() == nil then
		return false
	end
	if hero:buff(unarmedAbilityTracker()) ~= nil then
		return hero:buff(J.MonkEnergy.MonkAbility.FlurryEmpowerTracker) ~= nil
	end
	local stance = hero:buff(RingOfForce.BrawlersStance)
	if stance ~= nil and stance.active then
		return true
	end
	return false
end

function RingOfForce.unarmedGetsWeaponAugment(hero: any): boolean
	if hero.belongings:attackingWeapon() == nil or hero:buff(unarmedAbilityTracker()) ~= nil then
		return false
	end
	local stance = hero:buff(RingOfForce.BrawlersStance)
	if stance ~= nil and stance.active then
		return true
	end
	return false
end

-- ---------- BrawlersStance ----------

local Buff = J.Buff
local BrawlersStance =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfForce$BrawlersStance", Buff)
RingOfForce.BrawlersStance = BrawlersStance

function BrawlersStance:init()
	Buff.init(self)
	self.announced = true
	self.type = Buff.buffType.POSITIVE

	--buff must be active for at least 50 turns, to discourage micro-managing for max charges
	self.active = true
	self.minTurnsLeft = 0
end

function BrawlersStance:reset()
	if not self.active then
		--announce the buff
		self.target.sprite:showStatus(J.CharSprite.POSITIVE, J.Messages.titleCase(self:name()))
	end
	self.active = true
	self.minTurnsLeft = 50
end

function BrawlersStance:icon(): number
	local BuffIndicator = J.BuffIndicator
	return if self.active then BuffIndicator.DUEL_BRAWL else BuffIndicator.NONE
end

function BrawlersStance:act(): boolean
	self.minTurnsLeft -= 1

	if not self.active and self.minTurnsLeft <= 0 then
		self:detach()
	end

	self:spend(J.Actor.TICK)
	return true
end

BrawlersStance.ACTIVE = "active"
BrawlersStance.MIN_TURNS_LEFT = "min_turns_left"

function BrawlersStance:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BrawlersStance.ACTIVE, self.active)
	bundle:put(BrawlersStance.MIN_TURNS_LEFT, self.minTurnsLeft)
end

function BrawlersStance:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.active = bundle:getBoolean(BrawlersStance.ACTIVE)
	self.minTurnsLeft = bundle:getInt(BrawlersStance.MIN_TURNS_LEFT)
end

return RingOfForce
