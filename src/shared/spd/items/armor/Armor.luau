-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/Armor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Overloads (docs/PORTING.md section 9): DRMax()/DRMax(lvl), DRMin()/DRMin(lvl) and
-- STRReq()/STRReq(lvl) are one method each (no level is the original's no-argument method); the
-- static STRReq(tier, lvl) is `Armor.STRReq_`; upgrade()/upgrade(inscribe)/upgrade(n) is told
-- apart by the argument's type; inscribe() (a random glyph) and inscribe(glyph) by the number of
-- arguments, so inscribe(nil) removes the glyph.
--
-- Glyph.common, uncommon, rare and curses are filled on first use (Glyph.tables()), as Weapon's
-- enchantment tables are. The trinket and ring hooks give their no-trinket, no-ring values until
-- those packages are ported.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local JArray = J.JArray

local f32 = Jm.f32

local EquipableItem = J.EquipableItem
local Armor = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor", EquipableItem)

-- Buff.affect(ch, WarriorShield.class).setArmor(armor): no shield exists before its class does
local function affectWarriorShield(ch: any, armor: any)
	local WarriorShield = J.BrokenSeal.WarriorShield
	J.Buff.affect(ch, WarriorShield):setArmor(armor)
end

Armor.AC_DETACH = "DETACH"

Armor.Augment = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor$Augment", {
	{ "EVASION", 2, -1 },
	{ "DEFENSE", -2, 1 },
	{ "NONE", 0, 0 },
}, function(self: any, eva: number, df: number)
	self._evasionFactor = eva
	self._defenceFactor = df
end)
local Augment = Armor.Augment

function Augment:evasionFactor(level: number): number
	return Jm.round(f32((2 + level) * self._evasionFactor))
end

function Augment:defenseFactor(level: number): number
	return Jm.round(f32((2 + level) * self._defenceFactor))
end

local function enchantChanceMultiplier(): number
	return J.ParchmentScrap.enchantChanceMultiplier()
end
local function passiveIDDisabled(): boolean
	return J.ShardOfOblivion.passiveIDDisabled()
end

local USES_TO_ID = 10

-- Armor(tier)
function Armor:init(tier: number?)
	EquipableItem.init(self)
	self.augment = Augment.NONE

	self.glyph = nil
	self.glyphHardened = false
	self.curseInfusionBonus = false
	self.masteryPotionBonus = false

	self.seal = nil

	self.tier = 0

	self.usesLeftToID = USES_TO_ID
	self.availableUsesToID = USES_TO_ID / 2

	self.tier = tier or 0
end

local USES_LEFT_TO_ID = "uses_left_to_id"
local AVAILABLE_USES = "available_uses"
local GLYPH = "glyph"
local GLYPH_HARDENED = "glyph_hardened"
local CURSE_INFUSION_BONUS = "curse_infusion_bonus"
local MASTERY_POTION_BONUS = "mastery_potion_bonus"
local SEAL = "seal"
local AUGMENT = "augment"

function Armor:storeInBundle(bundle: any)
	EquipableItem.storeInBundle(self, bundle)
	bundle:put(USES_LEFT_TO_ID, self.usesLeftToID)
	bundle:put(AVAILABLE_USES, self.availableUsesToID)
	bundle:put(GLYPH, self.glyph)
	bundle:put(GLYPH_HARDENED, self.glyphHardened)
	bundle:put(CURSE_INFUSION_BONUS, self.curseInfusionBonus)
	bundle:put(MASTERY_POTION_BONUS, self.masteryPotionBonus)
	bundle:put(SEAL, self.seal)
	bundle:put(AUGMENT, self.augment)
end

function Armor:restoreFromBundle(bundle: any)
	EquipableItem.restoreFromBundle(self, bundle)
	self.usesLeftToID = bundle:getInt(USES_LEFT_TO_ID)
	self.availableUsesToID = bundle:getInt(AVAILABLE_USES)
	self:inscribe(bundle:get(GLYPH))
	self.glyphHardened = bundle:getBoolean(GLYPH_HARDENED)
	self.curseInfusionBonus = bundle:getBoolean(CURSE_INFUSION_BONUS)
	self.masteryPotionBonus = bundle:getBoolean(MASTERY_POTION_BONUS)
	self.seal = bundle:get(SEAL)

	self.augment = bundle:getEnum(AUGMENT, Augment)
end

function Armor:reset()
	EquipableItem.reset(self)
	self.usesLeftToID = USES_TO_ID
	self.availableUsesToID = USES_TO_ID / 2
	--armor can be kept in bones between runs, the seal cannot.
	self.seal = nil
end

function Armor:actions(hero: any): any
	local actions = EquipableItem.actions(self, hero)
	if self.seal ~= nil then
		actions:add(Armor.AC_DETACH)
	end
	return actions
end

function Armor:execute(hero: any, action: string?)
	EquipableItem.execute(self, hero, action)

	if action == Armor.AC_DETACH and self.seal ~= nil then
		local detaching = self:detachSeal()
		J.GLog.i(J.Messages.get(Armor, "detach_seal"))
		hero.sprite:operate(hero.pos)
		if not detaching:collect() then
			J.Dungeon.level:drop(detaching, hero.pos)
		end
		J.Item.updateQuickslot()
	end
end

function Armor:collect(container: any?): boolean
	if container == nil then
		return J.Item.collect(self)
	end
	if EquipableItem.collect(self, container) then
		local Dungeon = J.Dungeon
		if Dungeon.hero ~= nil and Dungeon.hero:isAlive() and self:isIdentified() and self.glyph ~= nil then
			J.Catalog.setSeen(Class.of(self.glyph))
			J.Statistics.itemTypesDiscovered:add(Class.of(self.glyph))
		end
		return true
	else
		return false
	end
end

function Armor:identify(byHero: boolean?): any
	if byHero == nil then
		byHero = true
	end
	local Dungeon = J.Dungeon
	if self.glyph ~= nil and byHero and Dungeon.hero ~= nil and Dungeon.hero:isAlive() then
		J.Catalog.setSeen(Class.of(self.glyph))
		J.Statistics.itemTypesDiscovered:add(Class.of(self.glyph))
	end
	return EquipableItem.identify(self, byHero)
end

function Armor:setIDReady()
	self.usesLeftToID = -1
end

function Armor:readyToIdentify(): boolean
	return not self:isIdentified() and self.usesLeftToID <= 0
end

function Armor:doEquip(hero: any): boolean
	-- 15/25% chance
	local Talent = J.Talent
	if
		hero.heroClass ~= J.HeroClass.CLERIC
		and hero:hasTalent(Talent.HOLY_INTUITION)
		and self.cursed
		and not self.cursedKnown
		and J.Random.Int(20) < 1 + 2 * hero:pointsInTalent(Talent.HOLY_INTUITION)
	then
		self.cursedKnown = true
		J.GLog.p(J.Messages.get(self, "curse_detected"))
		return false
	end

	self:detach(hero.belongings.backpack)

	local oldArmor = hero.belongings._armor
	if hero.belongings._armor == nil or hero.belongings._armor:doUnequip(hero, true, false) then
		hero.belongings._armor = self

		self.cursedKnown = true
		if self.cursed then
			EquipableItem.equipCursed(hero)
			J.GLog.n(J.Messages.get(Armor, "equip_cursed"))
		end

		hero.sprite:updateArmor()
		self:activate(hero)
		Talent.onItemEquipped(hero, self)
		hero:spend(self:timeToEquip(hero))

		local Dungeon = J.Dungeon
		if Dungeon.hero.heroClass == J.HeroClass.WARRIOR and self:checkSeal() == nil then
			local seal = if oldArmor ~= nil then oldArmor:checkSeal() else nil
			if seal ~= nil and (not self.cursed or (seal:getGlyph() ~= nil and seal:getGlyph():curse())) then
				local Messages = J.Messages
				local WndOptions = J.WndOptions
				local wnd = Class.make(
					WndOptions,
					Class.make(J.ItemSprite, J.ItemSpriteSheet.SEAL),
					Messages.titleCase(seal:trueName()),
					Messages.get(Armor, "seal_transfer"),
					Messages.get(Armor, "seal_transfer_yes"),
					Messages.get(Armor, "seal_transfer_no")
				)
				wnd.onSelect = function(this: any, index: number)
					WndOptions.onSelect(this, index)
					if index == 0 then
						seal:affixToArmor(self, oldArmor)
						J.Item.updateQuickslot()
					end
					WndOptions.hide(this)
				end
				wnd.hide = function(_this: any)
					--do nothing, must press button
				end
				J.GameScene.show(wnd)
			else
				hero:next()
			end
		else
			hero:next()
		end
		return true
	else
		self:collect(hero.belongings.backpack)
		return false
	end
end

function Armor:activate(ch: any)
	if self.seal ~= nil then
		affectWarriorShield(ch, self)
	end
end

function Armor:affixSeal(seal: any)
	self.seal = seal
	if seal:level() > 0 then
		--doesn't trigger upgrading logic such as affecting curses/glyphs
		local newLevel = self:trueLevel() + 1
		self:level(newLevel)
		J.Badges.validateItemLevelAquired(self)
	end
	if seal:getGlyph() ~= nil then
		self:inscribe(seal:getGlyph())
	end
	local Dungeon = J.Dungeon
	if self:isEquipped(Dungeon.hero) then
		affectWarriorShield(Dungeon.hero, self)
	end
end

function Armor:detachSeal(): any
	if self.seal ~= nil then
		local Dungeon = J.Dungeon
		if self:isEquipped(Dungeon.hero) then
			local sealBuff = Dungeon.hero:buff(J.BrokenSeal.WarriorShield)
			if sealBuff ~= nil then
				sealBuff:setArmor(nil)
			end
		end

		local detaching = self.seal
		self.seal = nil

		if detaching:level() > 0 then
			self:degrade()
		end
		if detaching:canTransferGlyph() then
			self:inscribe(nil)
		else
			detaching:setGlyph(nil)
		end
		return detaching
	else
		return nil
	end
end

function Armor:checkSeal(): any
	return self.seal
end

function Armor:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if EquipableItem.doUnequip(self, hero, collect, single) then
		hero.belongings._armor = nil
		hero.sprite:updateArmor()

		local sealBuff = hero:buff(J.BrokenSeal.WarriorShield)
		if sealBuff ~= nil then
			sealBuff:setArmor(nil)
		end

		return true
	else
		return false
	end
end

function Armor:isEquipped(hero: any): boolean
	return hero ~= nil and hero.belongings:armor() == self
end

-- DRMax() and DRMax(lvl)
function Armor:DRMax(lvl: number?): number
	if lvl == nil then
		return self:DRMax(self:buffedLvl())
	end
	if J.Dungeon.isChallenged(J.Challenges.NO_ARMOR) then
		return 1 + self.tier + lvl + self.augment:defenseFactor(lvl)
	end

	local max = self.tier * (2 + lvl) + self.augment:defenseFactor(lvl)
	if lvl > max then
		return Jm.idiv((lvl - max) + 1, 2)
	else
		return max
	end
end

-- DRMin() and DRMin(lvl)
function Armor:DRMin(lvl: number?): number
	if lvl == nil then
		return self:DRMin(self:buffedLvl())
	end
	if J.Dungeon.isChallenged(J.Challenges.NO_ARMOR) then
		return 0
	end

	local max = self:DRMax(lvl)
	if lvl >= max then
		return (lvl - max)
	else
		return lvl
	end
end

--This exists so we can test what a char's base evasion would be without armor affecting it
--more ugly static vars yaaay~
Armor.testingNoArmDefSkill = false

function Armor:evasionFactor(owner: any, evasion: number): number
	if Armor.testingNoArmDefSkill then
		return evasion
	end

	local Stone = J.Stone
	if self:hasGlyph(Stone, owner) and not Stone.testingEvasion() then
		return 0
	end

	if Class.isA(owner, J.Hero) then
		local aEnc = self:STRReq() - owner:STR()
		if aEnc > 0 then
			evasion = f32(evasion / 1.5 ^ aEnc)
		end

		local momentum = owner:buff(J.Momentum)
		if momentum ~= nil then
			evasion = f32(evasion + momentum:evasionBonus(owner.lvl, math.max(0, -aEnc)))
		end
	end

	return f32(evasion + self.augment:evasionFactor(self:buffedLvl()))
end

function Armor:speedFactor(owner: any, speed: number): number
	if Class.isA(owner, J.Hero) then
		local aEnc = self:STRReq() - owner:STR()
		if aEnc > 0 then
			speed = f32(speed / 1.2 ^ aEnc)
		end
	end

	return speed
end

-- level() reads (with the curse infusion bonus), level(value) sets
function Armor:level(value: number?): any
	if value ~= nil then
		return EquipableItem.level(self, value)
	end
	local level = EquipableItem.level(self)
	--TODO warrior's seal upgrade should probably be considered here too
	-- instead of being part of true level
	if self.curseInfusionBonus then
		level += 1 + Jm.idiv(level, 6)
	end
	return level
end

-- upgrade(), upgrade(inscribe), and upgrade(n) for n upgrades
function Armor:upgrade(inscribe: any?): any
	if type(inscribe) == "number" then
		return EquipableItem.upgrade(self, inscribe)
	elseif inscribe == nil then
		return self:upgrade(false)
	end

	local Random = J.Random
	if inscribe then
		if self.glyph == nil then
			self:inscribe(Armor.Glyph.random())
		end
	elseif self.glyph ~= nil then
		--chance to lose harden buff is 10/20/40/80/100% when upgrading from +6/7/8/9/10
		if self.glyphHardened then
			if self:level() >= 6 and Random.Float(10) < 2 ^ (self:level() - 6) then
				self.glyphHardened = false
			end

		--chance to remove curse is a static 33%
		elseif self:hasCurseGlyph() then
			if Random.Int(3) == 0 then
				self:inscribe(nil)
			end

		--otherwise chance to lose glyph is 10/20/40/80/100% when upgrading from +4/5/6/7/8
		else
			--the chance from +4/5, and then +6 can be set to 0% with metamorphed runic transference
			local lossChanceStart = 4
			local Dungeon = J.Dungeon
			if
				Dungeon.hero ~= nil
				and Dungeon.hero.heroClass ~= J.HeroClass.WARRIOR
				and Dungeon.hero:hasTalent(J.Talent.RUNIC_TRANSFERENCE)
			then
				lossChanceStart += 1 + Dungeon.hero:pointsInTalent(J.Talent.RUNIC_TRANSFERENCE)
			end

			if self:level() >= lossChanceStart and Random.Float(10) < 2 ^ (self:level() - 4) then
				self:inscribe(nil)
			end
		end
	end

	self.cursed = false

	if self.seal ~= nil and self.seal:level() == 0 then
		self.seal:upgrade()
	end

	return EquipableItem.upgrade(self)
end

function Armor:proc(attacker: any, defender: any, damage: number): number
	local Dungeon = J.Dungeon
	local Hero = J.Hero
	local Glyph = Armor.Glyph
	if defender:buff(J.MagicImmune) == nil then
		local trinityGlyph = nil
		--only when it's the hero or a char that uses the hero's armor
		local BodyFormBuff = J.BodyForm.BodyFormBuff
		if
			Dungeon.hero:buff(BodyFormBuff) ~= nil
			and (
				defender == Dungeon.hero
				or Class.isA(defender, J.PrismaticImage)
				or Class.isA(defender, J.ShadowClone.ShadowAlly)
			)
		then
			trinityGlyph = Dungeon.hero:buff(BodyFormBuff):glyph()
			if self.glyph ~= nil and trinityGlyph ~= nil and Class.of(trinityGlyph) == Class.of(self.glyph) then
				trinityGlyph = nil
			end
		end

		local HolyArmBuff = J.HolyWard.HolyArmBuff
		local HeroSubClass = J.HeroSubClass
		if Class.isA(defender, Hero) and self:isEquipped(defender) and defender:buff(HolyArmBuff) ~= nil then
			if self.glyph ~= nil and (defender.subClass == HeroSubClass.PALADIN or self:hasCurseGlyph()) then
				damage = self.glyph:proc(self, attacker, defender, damage)
			end
			if trinityGlyph ~= nil then
				damage = trinityGlyph:proc(self, attacker, defender, damage)
			end
			local blocking = if defender.subClass == HeroSubClass.PALADIN then 3 else 1
			damage -= Jm.round(f32(blocking * Glyph.genericProcChanceMultiplier(defender)))
		else
			if self.glyph ~= nil then
				damage = self.glyph:proc(self, attacker, defender, damage)
			end
			if trinityGlyph ~= nil then
				damage = trinityGlyph:proc(self, attacker, defender, damage)
			end
			--so that this effect procs for allies using this armor via aura of protection
			if
				defender.alignment == Dungeon.hero.alignment
				and Dungeon.hero:buff(J.AuraOfProtection.AuraBuff) ~= nil
				and (Dungeon.level:distance(defender.pos, Dungeon.hero.pos) <= 2 or defender:buff(
					J.LifeLinkSpell.LifeLinkSpellBuff
				) ~= nil)
				and Dungeon.hero:buff(HolyArmBuff) ~= nil
			then
				local blocking = if Dungeon.hero.subClass == HeroSubClass.PALADIN then 3 else 1
				damage -= Jm.round(f32(blocking * Glyph.genericProcChanceMultiplier(defender)))
			end
		end
		damage = math.max(damage, 0)
	end

	if not self.levelKnown and defender == Dungeon.hero then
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
				J.GLog.p(Messages.get(Armor, "identify"))
				J.Badges.validateItemLevelAquired(self)
			end
		end
	end

	return damage
end

function Armor:onHeroGainExp(levelPercent: number, hero: any)
	levelPercent = f32(levelPercent * J.Talent.itemIDSpeedFactor(hero, self))
	if not self.levelKnown and self:isEquipped(hero) and self.availableUsesToID <= USES_TO_ID / 2 then
		--gains enough uses to ID over 0.5 levels
		self.availableUsesToID = math.min(USES_TO_ID / 2, f32(self.availableUsesToID + f32(levelPercent * USES_TO_ID)))
	end
end

function Armor:name(): string
	local Dungeon = J.Dungeon
	if
		self:isEquipped(Dungeon.hero)
		and not self:hasCurseGlyph()
		and Dungeon.hero:buff(J.HolyWard.HolyArmBuff) ~= nil
		and (Dungeon.hero.subClass ~= J.HeroSubClass.PALADIN or self.glyph == nil)
	then
		return J.Messages.get(J.HolyWard, "glyph_name", EquipableItem.name(self))
	else
		return if self.glyph ~= nil and (self.cursedKnown or not self.glyph:curse())
			then self.glyph:name(EquipableItem.name(self))
			else EquipableItem.name(self)
	end
end

function Armor:info(): string
	local info = EquipableItem.info(self)

	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self.levelKnown then
		info ..= "\n\n" .. Messages.get(Armor, "curr_absorb", self.tier, self:DRMin(), self:DRMax(), self:STRReq())

		if Dungeon.hero ~= nil and self:STRReq() > Dungeon.hero:STR() then
			info ..= " " .. Messages.get(Armor, "too_heavy")
		end
	else
		info ..= "\n\n" .. Messages.get(Armor, "avg_absorb", self.tier, self:DRMin(0), self:DRMax(0), self:STRReq(0))

		if Dungeon.hero ~= nil and self:STRReq(0) > Dungeon.hero:STR() then
			info ..= " " .. Messages.get(Armor, "probably_too_heavy")
		end
	end

	if self.augment == Augment.EVASION then
		info ..= " " .. Messages.get(Armor, "evasion")
	elseif self.augment == Augment.DEFENSE then
		info ..= " " .. Messages.get(Armor, "defense")
	end

	if
		self:isEquipped(Dungeon.hero)
		and not self:hasCurseGlyph()
		and Dungeon.hero:buff(J.HolyWard.HolyArmBuff) ~= nil
		and (Dungeon.hero.subClass ~= J.HeroSubClass.PALADIN or self.glyph == nil)
	then
		local HolyWard = J.HolyWard
		info ..= "\n\n" .. Messages.capitalize(
			Messages.get(Armor, "inscribed", Messages.get(HolyWard, "glyph_name", Messages.get(Armor.Glyph, "glyph")))
		)
		info ..= " " .. Messages.get(HolyWard, "glyph_desc")
	elseif self.glyph ~= nil and (self.cursedKnown or not self.glyph:curse()) then
		info ..= "\n\n" .. Messages.capitalize(Messages.get(Armor, "inscribed", self.glyph:name()))
		if self.glyphHardened then
			info ..= " " .. Messages.get(Armor, "glyph_hardened")
		end
		info ..= " " .. self.glyph:desc()
	elseif self.glyphHardened then
		info ..= "\n\n" .. Messages.get(Armor, "hardened_no_glyph")
	end

	if self.cursed and self:isEquipped(Dungeon.hero) then
		info ..= "\n\n" .. Messages.get(Armor, "cursed_worn")
	elseif self.cursedKnown and self.cursed then
		info ..= "\n\n" .. Messages.get(Armor, "cursed")
	elseif not self:isIdentified() and self.cursedKnown then
		if self.glyph ~= nil and self.glyph:curse() then
			info ..= "\n\n" .. Messages.get(Armor, "weak_cursed")
		else
			info ..= "\n\n" .. Messages.get(Armor, "not_cursed")
		end
	end

	if self.seal ~= nil then
		info ..= "\n\n" .. Messages.get(Armor, "seal_attached", self.seal:maxShield(self.tier, self:level()))
	end

	return info
end

function Armor:emitter(): any
	if self.seal == nil then
		return EquipableItem.emitter(self)
	end
	local ItemSpriteSheet = J.ItemSpriteSheet
	local Speck = J.Speck
	local emitter = Class.make(J.Emitter)
	emitter:pos(
		f32(f32(ItemSpriteSheet.film:width(self._image) / 2) + 2),
		f32(ItemSpriteSheet.film:height(self._image) / 3)
	)
	emitter.fillTarget = false
	emitter:pour(Speck.factory(Speck.RED_LIGHT), f32(0.6))
	return emitter
end

function Armor:random(): any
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
	--15% chance to be inscribed
	local effectRoll = Random.Float()
	if effectRoll < f32(f32(0.3) * J.ParchmentScrap.curseChanceMultiplier()) then
		self:inscribe(Armor.Glyph.randomCurse())
		self.cursed = true
	elseif effectRoll >= f32(1 - f32(f32(0.15) * enchantChanceMultiplier())) then
		self:inscribe()
	end

	Random.popGenerator()

	return self
end

-- STRReq() and STRReq(lvl)
function Armor:STRReq(lvl: number?): number
	if lvl == nil then
		return self:STRReq(self:level())
	end
	local req = Armor.STRReq_(self.tier, lvl)
	if self.masteryPotionBonus then
		req -= 2
	end
	return req
end

-- the static STRReq(tier, lvl)
function Armor.STRReq_(tier: number, lvl: number): number
	lvl = math.max(0, lvl)

	--strength req decreases at +1,+3,+6,+10,etc.
	return (8 + Jm.round(tier * 2)) - Jm.idiv(Jm.toInt(math.sqrt(8 * lvl + 1) - 1), 2)
end

function Armor:value(): number
	if self.seal ~= nil then
		return 0
	end

	local price = 20 * self.tier
	if self:hasGoodGlyph() then
		price = Jm.toInt(price * 1.5)
	end
	if self.cursedKnown and (self.cursed or self:hasCurseGlyph()) then
		price = Jm.idiv(price, 2)
	end
	if self.levelKnown and self:level() > 0 then
		price *= (self:level() + 1)
	end
	if price < 1 then
		price = 1
	end
	return price
end

-- inscribe(glyph), and inscribe() for a random glyph other than the current one
function Armor:inscribe(...: any): any
	if select("#", ...) == 0 then
		local oldGlyphClass = if self.glyph ~= nil then Class.of(self.glyph) else nil
		local gl = Armor.Glyph.random(oldGlyphClass)

		return self:inscribe(gl)
	end
	local glyph = ...

	if glyph == nil or not glyph:curse() then
		self.curseInfusionBonus = false
	end
	self.glyph = glyph
	J.Item.updateQuickslot()
	--the hero needs runic transference to actually transfer, but we still attach the glyph here
	-- in case they take that talent in the future
	if self.seal ~= nil then
		self.seal:setGlyph(glyph)
	end
	local Dungeon = J.Dungeon
	if
		glyph ~= nil
		and self:isIdentified()
		and Dungeon.hero ~= nil
		and Dungeon.hero:isAlive()
		and Dungeon.hero.belongings:contains(self)
	then
		J.Catalog.setSeen(Class.of(glyph))
		J.Statistics.itemTypesDiscovered:add(Class.of(glyph))
	end
	return self
end

function Armor:hasGlyph(type_: any, owner: any): boolean
	local BodyFormBuff = J.BodyForm.BodyFormBuff
	if owner:buff(J.MagicImmune) ~= nil then
		return false
	elseif
		self.glyph ~= nil
		and not self.glyph:curse()
		and Class.isA(owner, J.Hero)
		and self:isEquipped(owner)
		and owner:buff(J.HolyWard.HolyArmBuff) ~= nil
		and owner.subClass ~= J.HeroSubClass.PALADIN
	then
		return false
	elseif
		owner:buff(BodyFormBuff) ~= nil
		and owner:buff(BodyFormBuff):glyph() ~= nil
		and Class.of(owner:buff(BodyFormBuff):glyph()) == type_
	then
		return true
	elseif self.glyph ~= nil then
		return Class.of(self.glyph) == type_
	else
		return false
	end
end

--these are not used to process specific glyph effects, so magic immune doesn't affect them
function Armor:hasGoodGlyph(): boolean
	return self.glyph ~= nil and not self.glyph:curse()
end

function Armor:hasCurseGlyph(): boolean
	return self.glyph ~= nil and self.glyph:curse()
end

local HOLY: any = nil

function Armor:glowing(): any
	local Dungeon = J.Dungeon
	if
		self:isEquipped(Dungeon.hero)
		and not self:hasCurseGlyph()
		and Dungeon.hero:buff(J.HolyWard.HolyArmBuff) ~= nil
		and (Dungeon.hero.subClass ~= J.HeroSubClass.PALADIN or self.glyph == nil)
	then
		if HOLY == nil then
			HOLY = Class.make(J.ItemSprite.Glowing, 0xFFFF00)
		end
		return HOLY
	else
		return if self.glyph ~= nil and (self.cursedKnown or not self.glyph:curse()) then self.glyph:glowing() else nil
	end
end

-- ---------- Glyph ----------

local Glyph = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.Armor$Glyph")
Class.implements(Glyph, J.Bundlable)
Armor.Glyph = Glyph

local A = "com.shatteredpixel.shatteredpixeldungeon.items.armor."

-- the static class tables, filled on first use (see the header); the four random functions call it
function Glyph.tables()
	if Glyph.common ~= nil then
		return
	end
	local function classes(...: string): any
		local n = select("#", ...)
		local a = JArray.new(n)
		for i = 1, n do
			a[i - 1] = J.Item.classFor(A .. (select(i, ...)))
		end
		return a
	end

	Glyph.common = classes("glyphs.Obfuscation", "glyphs.Swiftness", "glyphs.Viscosity", "glyphs.Potential")

	Glyph.uncommon = classes(
		"glyphs.Brimstone",
		"glyphs.Stone",
		"glyphs.Entanglement",
		"glyphs.Repulsion",
		"glyphs.Camouflage",
		"glyphs.Flow"
	)

	Glyph.rare = classes("glyphs.Affection", "glyphs.AntiMagic", "glyphs.Thorns")

	Glyph.curses = classes(
		"curses.AntiEntropy",
		"curses.Corrosion",
		"curses.Displacement",
		"curses.Metabolism",
		"curses.Multiplicity",
		"curses.Stench",
		"curses.Overgrowth",
		"curses.Bulk"
	)
end

Glyph.typeChances = JArray.of(
	50, --12.5% each
	40, --6.67% each
	10 --3.33% each
)

-- public abstract int proc( Armor armor, Char attacker, Char defender, int damage );
function Glyph:proc(_armor: any, _attacker: any, _defender: any, _damage: number): number
	error("abstract method Glyph.proc called on " .. tostring(Class.of(self)), 2)
end

function Glyph:procChanceMultiplier(defender: any): number
	return Glyph.genericProcChanceMultiplier(defender)
end

function Glyph.genericProcChanceMultiplier(defender: any): number
	local multi = J.RingOfArcana.enchantPowerMultiplier(defender)

	local Dungeon = J.Dungeon
	local AuraBuff = if true then J.AuraOfProtection.AuraBuff else J.AuraOfProtection.AuraBuff
	local LifeLinkSpellBuff = if true then J.LifeLinkSpell.LifeLinkSpellBuff else J.LifeLinkSpell.LifeLinkSpellBuff
	if
		Dungeon.hero.alignment == defender.alignment
		and Dungeon.hero:buff(AuraBuff) ~= nil
		and (Dungeon.level:distance(defender.pos, Dungeon.hero.pos) <= 2 or defender:buff(LifeLinkSpellBuff) ~= nil)
	then
		multi = f32(multi + f32(f32(0.25) + f32(f32(0.25) * Dungeon.hero:pointsInTalent(J.Talent.AURA_OF_PROTECTION))))
	end

	return multi
end

-- name(), and name(armorName)
function Glyph:name(armorName: string?): string
	local Messages = J.Messages
	if armorName == nil then
		if not self:curse() then
			return self:name(Messages.get(self, "glyph"))
		else
			return self:name(Messages.get(J.Item, "curse"))
		end
	end
	return Messages.get(self, "name", armorName)
end

function Glyph:desc(): string
	return J.Messages.get(self, "desc")
end

function Glyph:curse(): boolean
	return false
end

function Glyph:restoreFromBundle(_bundle: any) end

function Glyph:storeInBundle(_bundle: any) end

-- public abstract ItemSprite.Glowing glowing();
function Glyph:glowing(): any
	error("abstract method Glyph.glowing called on " .. tostring(Class.of(self)), 2)
end

local function random(...: any): any
	local r = J.Random.chances(Glyph.typeChances)
	if r == 1 then
		return Glyph.randomUncommon(...)
	elseif r == 2 then
		return Glyph.randomRare(...)
	else
		return Glyph.randomCommon(...)
	end
end

-- random(toIgnore...)
function Glyph.random(...: any): any
	return random(...)
end

-- a random class of `list` that is not in toIgnore, made; or random() when there is none
local function pick(list: any, ...: any): any
	local glyphs = Class.make(J.ArrayList, list)
	glyphs:removeAll(J.ArrayList.of(...))
	if glyphs:isEmpty() then
		return random()
	else
		return J.Item.newInstance(J.Random.element(glyphs))
	end
end

function Glyph.randomCommon(...: any): any
	Glyph.tables()
	return pick(Glyph.common, ...)
end

function Glyph.randomUncommon(...: any): any
	Glyph.tables()
	return pick(Glyph.uncommon, ...)
end

function Glyph.randomRare(...: any): any
	Glyph.tables()
	return pick(Glyph.rare, ...)
end

function Glyph.randomCurse(...: any): any
	Glyph.tables()
	return pick(Glyph.curses, ...)
end

return Armor
