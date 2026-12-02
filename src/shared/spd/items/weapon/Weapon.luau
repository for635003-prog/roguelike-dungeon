-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/Weapon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Overloads (docs/PORTING.md section 9): STRReq() / STRReq(lvl) is one method (no level is
-- level()), the static STRReq(tier, lvl) is `Weapon.STRReq_`; upgrade() / upgrade(enchant) /
-- upgrade(n) is one method told apart by the argument's type; enchant() (a random enchantment) and
-- enchant(ench) are told apart by the number of arguments, so enchant(nil) removes the enchantment;
-- Augment's damageFactor(float) is `damageFactorFloat`.
--
-- Enchantment.common, uncommon, rare and curses are filled on first use (Enchantment.tables()), not
-- when Weapon loads: their classes extend Enchantment, so loading them from Weapon's static
-- initializer would be a require cycle.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local JArray = J.JArray

local f32 = Jm.f32

local KindOfWeapon = J.KindOfWeapon
local Weapon = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon", KindOfWeapon)

Weapon.Augment = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon$Augment", {
	{ "SPEED", f32(0.7), f32(2 / 3) },
	{ "DAMAGE", f32(1.5), f32(5 / 3) },
	{ "NONE", f32(1.0), f32(1) },
}, function(self: any, dmg: number, dly: number)
	self._damageFactor = dmg
	self._delayFactor = dly
end)
local Augment = Weapon.Augment

function Augment:damageFactor(dmg: number): number
	return Jm.round(f32(dmg * self._damageFactor))
end

-- damageFactor(float)
function Augment:damageFactorFloat(dmg: number): number
	return f32(dmg * self._damageFactor)
end

function Augment:delayFactor(dly: number): number
	return f32(dly * self._delayFactor)
end

local function enchantChanceMultiplier(): number
	return J.ParchmentScrap.enchantChanceMultiplier()
end
local function enchantPowerMultiplier(target: any): number
	return J.RingOfArcana.enchantPowerMultiplier(target)
end
-- ShardOfOblivion.passiveIDDisabled(): false while no trinket can be held
local function passiveIDDisabled(): boolean
	return J.ShardOfOblivion.passiveIDDisabled()
end

function Weapon:init()
	KindOfWeapon.init(self)
	self.ACC = 1 -- Accuracy modifier
	self.DLY = 1 -- Speed modifier
	self.RCH = 1 -- Reach modifier (only applies to melee hits)

	self.augment = Augment.NONE

	self.usesLeftToID = self:usesToID()
	self.availableUsesToID = f32(self:usesToID() / 2)

	self.enchantment = nil
	self.enchantHardened = false
	self.curseInfusionBonus = false
	self.masteryPotionBonus = false
end

function Weapon:usesToID(): number
	return 20
end

function Weapon:proc(attacker: any, defender: any, damage: number): number
	local Dungeon = J.Dungeon
	local Hero = J.Hero
	local Enchantment = Weapon.Enchantment
	if attacker:buff(J.MagicImmune) == nil then
		local trinityEnchant = nil
		--only when it's the hero or a char that uses the hero's weapon
		local BodyFormBuff = J.BodyForm.BodyFormBuff
		if
			Dungeon.hero:buff(BodyFormBuff) ~= nil
			and Class.isA(self, J.MeleeWeapon)
			and (
				attacker == Dungeon.hero
				or Class.isA(attacker, J.MirrorImage)
				or Class.isA(attacker, J.ShadowClone.ShadowAlly)
			)
		then
			trinityEnchant = Dungeon.hero:buff(BodyFormBuff):enchant()
			if
				self.enchantment ~= nil
				and trinityEnchant ~= nil
				and Class.of(trinityEnchant) == Class.of(self.enchantment)
			then
				trinityEnchant = nil
			end
		end

		local HolyWeapon = J.HolyWeapon
		local HeroSubClass = J.HeroSubClass
		if
			Class.isA(attacker, Hero)
			and self:isEquipped(attacker)
			and attacker:buff(J.HolyWeapon.HolyWepBuff) ~= nil
		then
			if self.enchantment ~= nil and (attacker.subClass == HeroSubClass.PALADIN or self:hasCurseEnchant()) then
				damage = self.enchantment:proc(self, attacker, defender, damage)
			end
			if defender:isAlive() and trinityEnchant ~= nil then
				damage = trinityEnchant:proc(self, attacker, defender, damage)
			end
			if defender:isAlive() then
				local dmg = if attacker.subClass == HeroSubClass.PALADIN then 6 else 2
				defender:damage(
					Jm.round(f32(dmg * Enchantment.genericProcChanceMultiplier(attacker))),
					HolyWeapon.INSTANCE
				)
			end
		else
			if self.enchantment ~= nil then
				damage = self.enchantment:proc(self, attacker, defender, damage)
			end

			if defender:isAlive() and trinityEnchant ~= nil then
				damage = trinityEnchant:proc(self, attacker, defender, damage)
			end
		end

		local Smite = J.Smite
		if
			Class.isA(attacker, Hero)
			and self:isEquipped(attacker)
			and attacker:buff(J.Smite.SmiteTracker) ~= nil
			and defender:isAlive()
		then
			defender:damage(Smite.bonusDmg(attacker, defender), Smite.INSTANCE)
		end
	end

	--do not progress toward ID in the specific case of a missile weapon with no parent using
	-- up it's last shot, as in this case there's nothing left to ID anyway
	if Class.isA(self, J.MissileWeapon) and self:durabilityLeft() <= self:durabilityPerUse() and self.parent == nil then
		return damage
	end

	if not self.levelKnown and attacker == Dungeon.hero then
		local uses = math.min(self.availableUsesToID, J.Talent.itemIDSpeedFactor(Dungeon.hero, self))
		self.availableUsesToID = f32(self.availableUsesToID - uses)
		self.usesLeftToID = f32(self.usesLeftToID - uses)
		if self.usesLeftToID <= 0 then
			local Messages = J.Messages
			if passiveIDDisabled() then
				if self.usesLeftToID > -1 then
					J.GLog.p(Messages.get(J.ShardOfOblivion, "identify_ready"), self:name())
				end
				self:setIDReady()
			else
				self:identify()
				J.GLog.p(Messages.get(Weapon, "identify"))
				J.Badges.validateItemLevelAquired(self)
			end
		end
	end

	return damage
end

function Weapon:onHeroGainExp(levelPercent: number, hero: any)
	levelPercent = f32(levelPercent * J.Talent.itemIDSpeedFactor(hero, self))
	if
		not self.levelKnown
		and (self:isEquipped(hero) or Class.isA(self, J.MissileWeapon))
		and self.availableUsesToID <= f32(self:usesToID() / 2)
	then
		--gains enough uses to ID over 0.5 levels
		self.availableUsesToID =
			math.min(f32(self:usesToID() / 2), f32(self.availableUsesToID + f32(levelPercent * self:usesToID())))
	end
end

local USES_LEFT_TO_ID = "uses_left_to_id"
local AVAILABLE_USES = "available_uses"
local ENCHANTMENT = "enchantment"
local ENCHANT_HARDENED = "enchant_hardened"
local CURSE_INFUSION_BONUS = "curse_infusion_bonus"
local MASTERY_POTION_BONUS = "mastery_potion_bonus"
local AUGMENT = "augment"

function Weapon:storeInBundle(bundle: any)
	KindOfWeapon.storeInBundle(self, bundle)
	bundle:put(USES_LEFT_TO_ID, self.usesLeftToID)
	bundle:put(AVAILABLE_USES, self.availableUsesToID)
	bundle:put(ENCHANTMENT, self.enchantment)
	bundle:put(ENCHANT_HARDENED, self.enchantHardened)
	bundle:put(CURSE_INFUSION_BONUS, self.curseInfusionBonus)
	bundle:put(MASTERY_POTION_BONUS, self.masteryPotionBonus)
	bundle:put(AUGMENT, self.augment)
end

function Weapon:restoreFromBundle(bundle: any)
	KindOfWeapon.restoreFromBundle(self, bundle)
	self.usesLeftToID = bundle:getFloat(USES_LEFT_TO_ID)
	self.availableUsesToID = bundle:getFloat(AVAILABLE_USES)
	self.enchantment = bundle:get(ENCHANTMENT)
	self.enchantHardened = bundle:getBoolean(ENCHANT_HARDENED)
	self.curseInfusionBonus = bundle:getBoolean(CURSE_INFUSION_BONUS)
	self.masteryPotionBonus = bundle:getBoolean(MASTERY_POTION_BONUS)

	self.augment = bundle:getEnum(AUGMENT, Augment)
end

function Weapon:reset()
	KindOfWeapon.reset(self)
	self.usesLeftToID = self:usesToID()
	self.availableUsesToID = f32(self:usesToID() / 2)
end

function Weapon:collect(container: any?): boolean
	if container == nil then
		return J.Item.collect(self)
	end
	if KindOfWeapon.collect(self, container) then
		local Dungeon = J.Dungeon
		if Dungeon.hero ~= nil and Dungeon.hero:isAlive() and self:isIdentified() and self.enchantment ~= nil then
			J.Catalog.setSeen(Class.of(self.enchantment))
			J.Statistics.itemTypesDiscovered:add(Class.of(self.enchantment))
		end
		return true
	else
		return false
	end
end

function Weapon:identify(byHero: boolean?): any
	if byHero == nil then
		byHero = true
	end
	local Dungeon = J.Dungeon
	if self.enchantment ~= nil and byHero and Dungeon.hero ~= nil and Dungeon.hero:isAlive() then
		J.Catalog.setSeen(Class.of(self.enchantment))
		J.Statistics.itemTypesDiscovered:add(Class.of(self.enchantment))
	end
	return KindOfWeapon.identify(self, byHero)
end

function Weapon:setIDReady()
	self.usesLeftToID = -1
end

function Weapon:readyToIdentify(): boolean
	return not self:isIdentified() and self.usesLeftToID <= 0
end

function Weapon:accuracyFactor(owner: any, _target: any): number
	local encumbrance = 0

	if Class.isA(owner, J.Hero) then
		encumbrance = self:STRReq() - owner:STR()
	end

	local ACC = self.ACC

	local Wayward = J.Wayward
	local WaywardBuff = J.Wayward.WaywardBuff
	if owner:buff(WaywardBuff) ~= nil and Class.isA(self.enchantment, Wayward) then
		ACC = f32(ACC / 5)
	end

	return if encumbrance > 0 then f32(ACC / 1.5 ^ encumbrance) else ACC
end

function Weapon:delayFactor(owner: any): number
	return f32(self:baseDelay(owner) * f32(1 / self:speedMultiplier(owner)))
end

function Weapon:baseDelay(owner: any): number
	local delay = self.augment:delayFactor(self.DLY)
	if Class.isA(owner, J.Hero) then
		local encumbrance = self:STRReq() - owner:STR()
		if encumbrance > 0 then
			delay = f32(delay * 1.2 ^ encumbrance)
		end
	end

	return delay
end

function Weapon:speedMultiplier(owner: any): number
	local multi = J.RingOfFuror.attackSpeedMultiplier(owner)

	local Scimitar = J.Scimitar
	local SwordDance = Scimitar.SwordDance
	if owner:buff(SwordDance) ~= nil then
		multi = f32(multi + f32(0.6))
	end

	return multi
end

function Weapon:reachFactor(owner: any): number
	local reach = self.RCH
	local Hero = J.Hero
	if Class.isA(owner, Hero) and J.RingOfForce.fightingUnarmed(owner) then
		reach = 1 --brawlers stance benefits from enchantments, but not innate reach
		if not J.RingOfForce.unarmedGetsWeaponEnchantment(owner) then
			return reach
		end
	end
	if Class.isA(owner, Hero) and owner:buff(J.AscendedForm.AscendBuff) ~= nil then
		reach += 2
	end
	if self:hasEnchant(J.Projecting, owner) then
		return reach + Jm.round(Weapon.Enchantment.genericProcChanceMultiplier(owner))
	else
		return reach
	end
end

-- STRReq(), and the abstract STRReq(lvl)
function Weapon:STRReq(lvl: number?): number
	if lvl == nil then
		return self:STRReq(self:level())
	end
	error("abstract method Weapon.STRReq called on " .. tostring(Class.of(self)), 2)
end

-- the static STRReq(tier, lvl)
function Weapon.STRReq_(tier: number, lvl: number): number
	lvl = math.max(0, lvl)

	--strength req decreases at +1,+3,+6,+10,etc.
	return (8 + tier * 2) - Jm.idiv(Jm.toInt(math.sqrt(8 * lvl + 1) - 1), 2)
end

-- level() reads (with the curse infusion bonus), level(value) sets
function Weapon:level(value: number?): any
	if value ~= nil then
		return KindOfWeapon.level(self, value)
	end
	local level = KindOfWeapon.level(self)
	if self.curseInfusionBonus then
		level += 1 + Jm.idiv(level, 6)
	end
	return level
end

-- upgrade(), upgrade(enchant), and upgrade(n) for n upgrades
function Weapon:upgrade(enchant: any?): any
	if type(enchant) == "number" then
		return KindOfWeapon.upgrade(self, enchant)
	elseif enchant == nil then
		return self:upgrade(false)
	end

	local Random = J.Random
	if enchant then
		if self.enchantment == nil then
			self:enchant(Weapon.Enchantment.random())
		end
	elseif self.enchantment ~= nil then
		--chance to lose harden buff is 10/20/40/80/100% when upgrading from +6/7/8/9/10
		if self.enchantHardened then
			if self:level() >= 6 and Random.Float(10) < 2 ^ (self:level() - 6) then
				self.enchantHardened = false
			end

		--chance to remove curse is a static 33%
		elseif self:hasCurseEnchant() then
			if Random.Int(3) == 0 then
				self:enchant(nil)
			end

		--otherwise chance to lose enchant is 10/20/40/80/100% when upgrading from +4/5/6/7/8
		elseif self:level() >= 4 and Random.Float(10) < 2 ^ (self:level() - 4) then
			self:enchant(nil)
		end

		--if we still have a crystal enchant, repair it (just like thrown weapon repair)
		if Class.isA(self.enchantment, J.Crystal) then
			self.enchantment:repair(self, false, 100)
		end
	end

	self.cursed = false

	return KindOfWeapon.upgrade(self)
end

function Weapon:name(): string
	local Dungeon = J.Dungeon
	local HolyWeapon = J.HolyWeapon
	local HolyWepBuff = HolyWeapon.HolyWepBuff
	if
		self:isEquipped(Dungeon.hero)
		and not self:hasCurseEnchant()
		and Dungeon.hero:buff(HolyWepBuff) ~= nil
		and (Dungeon.hero.subClass ~= J.HeroSubClass.PALADIN or self.enchantment == nil)
	then
		return J.Messages.get(HolyWeapon, "ench_name", KindOfWeapon.name(self))
	else
		return if self.enchantment ~= nil and (self.cursedKnown or not self.enchantment:curse())
			then self.enchantment:name(KindOfWeapon.name(self))
			else KindOfWeapon.name(self)
	end
end

function Weapon:random(): any
	local Random = J.Random
	--+0: 75% (3/4)
	--+1: 20% (4/20)
	--+2: 5%  (1/20)
	local n = 0
	if Random.Int(4) == 0 then
		n += 1
		if Random.Int(5) == 0 then
			n += 1
		end
	end
	self:level(n)

	--we use a separate RNG here so that variance due to things like parchment scrap
	--does not affect levelgen
	Random.pushGenerator(Random.Long())

	--30% chance to be cursed
	--10% chance to be enchanted
	local effectRoll = Random.Float()
	if effectRoll < f32(f32(0.3) * J.ParchmentScrap.curseChanceMultiplier()) then
		self:enchant(Weapon.Enchantment.randomCurse())
		self.cursed = true
	elseif effectRoll >= f32(1 - f32(f32(0.1) * enchantChanceMultiplier())) then
		self:enchant()
	end

	Random.popGenerator()

	return self
end

-- enchant(ench), and enchant() for a random enchantment other than the current one
function Weapon:enchant(...: any): any
	if select("#", ...) == 0 then
		local oldEnchantment = if self.enchantment ~= nil then Class.of(self.enchantment) else nil
		local ench = Weapon.Enchantment.random(oldEnchantment)

		return self:enchant(ench)
	end
	local ench = ...

	if ench == nil or not ench:curse() then
		self.curseInfusionBonus = false
	end
	self.enchantment = ench
	J.Item.updateQuickslot()
	local Dungeon = J.Dungeon
	if
		ench ~= nil
		and self:isIdentified()
		and Dungeon.hero ~= nil
		and Dungeon.hero:isAlive()
		and Dungeon.hero.belongings:contains(self)
	then
		J.Catalog.setSeen(Class.of(ench))
		J.Statistics.itemTypesDiscovered:add(Class.of(ench))
	end
	return self
end

function Weapon:hasEnchant(type_: any, owner: any): boolean
	local HolyWepBuff = J.HolyWeapon.HolyWepBuff
	local BodyFormBuff = J.BodyForm.BodyFormBuff
	if owner:buff(J.MagicImmune) ~= nil then
		return false
	elseif
		self.enchantment ~= nil
		and not self.enchantment:curse()
		and Class.isA(owner, J.Hero)
		and self:isEquipped(owner)
		and owner:buff(HolyWepBuff) ~= nil
		and owner.subClass ~= J.HeroSubClass.PALADIN
	then
		return false
	elseif
		owner:buff(BodyFormBuff) ~= nil
		and owner:buff(BodyFormBuff):enchant() ~= nil
		and Class.of(owner:buff(BodyFormBuff):enchant()) == type_
	then
		return true
	elseif self.enchantment ~= nil then
		return Class.of(self.enchantment) == type_
	else
		return false
	end
end

--these are not used to process specific enchant effects, so magic immune doesn't affect them
function Weapon:hasGoodEnchant(): boolean
	return self.enchantment ~= nil and not self.enchantment:curse()
end

function Weapon:hasCurseEnchant(): boolean
	return self.enchantment ~= nil and self.enchantment:curse()
end

local HOLY: any = nil

function Weapon:glowing(): any
	local Dungeon = J.Dungeon
	local HolyWepBuff = J.HolyWeapon.HolyWepBuff
	if
		self:isEquipped(Dungeon.hero)
		and not self:hasCurseEnchant()
		and Dungeon.hero:buff(HolyWepBuff) ~= nil
		and (Dungeon.hero.subClass ~= J.HeroSubClass.PALADIN or self.enchantment == nil)
	then
		if HOLY == nil then
			HOLY = Class.make(J.ItemSprite.Glowing, 0xFFFF00)
		end
		return HOLY
	else
		return if self.enchantment ~= nil and (self.cursedKnown or not self.enchantment:curse())
			then self.enchantment:glowing()
			else nil
	end
end

-- ---------- Enchantment ----------

local Enchantment = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.Weapon$Enchantment")
Class.implements(Enchantment, J.Bundlable)
Weapon.Enchantment = Enchantment

local E = "com.shatteredpixel.shatteredpixeldungeon.items.weapon."

-- the static class tables, filled on first use (see the header); the four random functions call it
function Enchantment.tables()
	if Enchantment.common ~= nil then
		return
	end
	local function classes(...: string): any
		local n = select("#", ...)
		local a = JArray.new(n)
		for i = 1, n do
			a[i - 1] = J.Item.classFor(E .. (select(i, ...)))
		end
		return a
	end

	Enchantment.common = classes(
		"enchantments.Blazing",
		"enchantments.Chilling",
		"enchantments.Kinetic",
		"enchantments.Shocking",
		"enchantments.Venomous"
	)

	Enchantment.uncommon = classes(
		"enchantments.Blocking",
		"enchantments.Blooming",
		"enchantments.Eldritch",
		"enchantments.Elastic",
		"enchantments.Lucky",
		"enchantments.Projecting",
		"enchantments.Unstable",
		"enchantments.Vorpal"
	)

	Enchantment.rare =
		classes("enchantments.Corrupting", "enchantments.Crystal", "enchantments.Grim", "enchantments.Vampiric")

	Enchantment.curses = classes(
		"curses.Annoying",
		"curses.Displacing",
		"curses.Dazzling",
		"curses.Explosive",
		"curses.Friendly",
		"curses.Polarized",
		"curses.Pressurized",
		"curses.Sacrificial",
		"curses.Wayward",
		"curses.Wondrous"
	)
end

Enchantment.typeChances = JArray.of(
	50, --10% each
	40, --5%  each
	10 --2.5% each
)

-- public abstract int proc( Weapon weapon, Char attacker, Char defender, int damage );
function Enchantment:proc(_weapon: any, _attacker: any, _defender: any, _damage: number): number
	error("abstract method Enchantment.proc called on " .. tostring(Class.of(self)), 2)
end

function Enchantment:procChanceMultiplier(attacker: any): number
	return Enchantment.genericProcChanceMultiplier(attacker)
end

function Enchantment.genericProcChanceMultiplier(attacker: any): number
	local multi = enchantPowerMultiplier(attacker)
	local rage = attacker:buff(J.Berserk)
	if rage ~= nil then
		multi = rage:enchantFactor(multi)
	end

	local RunicSlashTracker = if true then J.RunicBlade.RunicSlashTracker else J.RunicBlade.RunicSlashTracker
	if attacker:buff(RunicSlashTracker) ~= nil then
		multi = f32(multi + attacker:buff(RunicSlashTracker).boost)
		attacker:buff(RunicSlashTracker):detach()
	end

	local SmiteTracker = J.Smite.SmiteTracker
	if attacker:buff(SmiteTracker) ~= nil then
		multi = f32(multi + 3)
	end

	local DirectedPowerTracker = if true
		then J.ElementalStrike.DirectedPowerTracker
		else J.ElementalStrike.DirectedPowerTracker
	if attacker:buff(DirectedPowerTracker) ~= nil then
		multi = f32(multi + attacker:buff(DirectedPowerTracker).enchBoost)
		attacker:buff(DirectedPowerTracker):detach()
	end

	local Talent = J.Talent
	if attacker:buff(Talent.SpiritBladesTracker) ~= nil and attacker:pointsInTalent(Talent.SPIRIT_BLADES) == 4 then
		multi = f32(multi + f32(0.1))
	end
	if attacker:buff(Talent.StrikingWaveTracker) ~= nil and attacker:pointsInTalent(Talent.STRIKING_WAVE) == 4 then
		multi = f32(multi + f32(0.2))
	end

	return multi
end

-- name(), and name(weaponName)
function Enchantment:name(weaponName: string?): string
	local Messages = J.Messages
	if weaponName == nil then
		if not self:curse() then
			return self:name(Messages.get(self, "enchant"))
		else
			return self:name(Messages.get(J.Item, "curse"))
		end
	end
	return Messages.get(self, "name", weaponName)
end

function Enchantment:desc(): string
	return J.Messages.get(self, "desc")
end

function Enchantment:curse(): boolean
	return false
end

function Enchantment:restoreFromBundle(_bundle: any) end

function Enchantment:storeInBundle(_bundle: any) end

-- public abstract ItemSprite.Glowing glowing();
function Enchantment:glowing(): any
	error("abstract method Enchantment.glowing called on " .. tostring(Class.of(self)), 2)
end

local function random(...: any): any
	local Random = J.Random
	local r = Random.chances(Enchantment.typeChances)
	if r == 1 then
		return Enchantment.randomUncommon(...)
	elseif r == 2 then
		return Enchantment.randomRare(...)
	else
		return Enchantment.randomCommon(...)
	end
end

-- random(toIgnore...)
function Enchantment.random(...: any): any
	return random(...)
end

-- a random class of `list` that is not in toIgnore, made; or random() when there is none
local function pick(list: any, ...: any): any
	local enchants = Class.make(J.ArrayList, list)
	enchants:removeAll(J.ArrayList.of(...))
	if enchants:isEmpty() then
		return random()
	else
		return J.Item.newInstance(J.Random.element(enchants))
	end
end

function Enchantment.randomCommon(...: any): any
	Enchantment.tables()
	return pick(Enchantment.common, ...)
end

function Enchantment.randomUncommon(...: any): any
	Enchantment.tables()
	return pick(Enchantment.uncommon, ...)
end

function Enchantment.randomRare(...: any): any
	Enchantment.tables()
	return pick(Enchantment.rare, ...)
end

function Enchantment.randomCurse(...: any): any
	Enchantment.tables()
	return pick(Enchantment.curses, ...)
end

return Weapon
