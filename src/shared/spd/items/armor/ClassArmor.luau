-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/ClassArmor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static upgrade(Hero, Armor) shares its name with Item's instance upgrade(), so it is
-- `ClassArmor.upgrade_` (docs/PORTING.md section 9). Charger is a non-static inner class: it is
-- marked with Class.inner and keeps its outer armor in `armor`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Armor = J.Armor
local ClassArmor = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.ClassArmor", Armor)

local AC_ABILITY = "ABILITY"
local AC_TRANSFER = "TRANSFER"
ClassArmor.AC_ABILITY = AC_ABILITY
ClassArmor.AC_TRANSFER = AC_TRANSFER

function ClassArmor:init()
	Armor.init(self, 5)
	self.levelKnown = true
	self.cursedKnown = true
	self._defaultAction = AC_ABILITY

	self.bones = false

	self.charger = nil
	self.charge = 0
end

function ClassArmor:activate(ch: any)
	Armor.activate(self, ch)
	self.charger = Class.make(ClassArmor.Charger, self)
	self.charger:attachTo(ch)
end

function ClassArmor:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if Armor.doUnequip(self, hero, collect, single) then
		if self.charger ~= nil then
			self.charger:detach()
			self.charger = nil
		end
		return true
	else
		return false
	end
end

function ClassArmor:targetingPos(user: any, dst: number): number
	return user.armorAbility:targetedPos(user, dst)
end

-- the static upgrade(Hero owner, Armor armor)
function ClassArmor.upgrade_(owner: any, armor: any): any
	local classArmor = nil

	local HeroClass = J.HeroClass
	local heroClass = owner.heroClass
	if heroClass == HeroClass.WARRIOR then
		classArmor = Class.make(J.WarriorArmor)
	elseif heroClass == HeroClass.ROGUE then
		classArmor = Class.make(J.RogueArmor)
	elseif heroClass == HeroClass.MAGE then
		classArmor = Class.make(J.MageArmor)
	elseif heroClass == HeroClass.HUNTRESS then
		classArmor = Class.make(J.HuntressArmor)
	elseif heroClass == HeroClass.DUELIST then
		classArmor = Class.make(J.DuelistArmor)
	elseif heroClass == HeroClass.CLERIC then
		classArmor = Class.make(J.ClericArmor)
	end

	classArmor:level(armor:trueLevel())
	classArmor.tier = armor.tier
	classArmor.augment = armor.augment
	classArmor:inscribe(armor.glyph)
	if armor.seal ~= nil then
		classArmor.seal = armor.seal
	end
	classArmor.glyphHardened = armor.glyphHardened
	classArmor.cursed = armor.cursed
	classArmor.curseInfusionBonus = armor.curseInfusionBonus
	classArmor.masteryPotionBonus = armor.masteryPotionBonus
	if armor.levelKnown and armor.cursedKnown then
		classArmor:identify()
	else
		classArmor.levelKnown = armor.levelKnown
		classArmor.cursedKnown = true
	end

	classArmor.charge = 50

	return classArmor
end

local ARMOR_TIER = "armortier"
local CHARGE = "charge"

function ClassArmor:storeInBundle(bundle: any)
	Armor.storeInBundle(self, bundle)
	bundle:put(ARMOR_TIER, self.tier)
	bundle:put(CHARGE, self.charge)
end

function ClassArmor:restoreFromBundle(bundle: any)
	Armor.restoreFromBundle(self, bundle)
	self.tier = bundle:getInt(ARMOR_TIER)
	self.charge = bundle:getFloat(CHARGE)
end

function ClassArmor:actions(hero: any): any
	local actions = Armor.actions(self, hero)
	if self:isEquipped(hero) then
		actions:add(AC_ABILITY)
	end
	actions:add(AC_TRANSFER)
	return actions
end

function ClassArmor:actionName(action: string, hero: any): string
	if hero.armorAbility ~= nil and action == AC_ABILITY then
		return J.Messages.upperCase(hero.armorAbility:name())
	else
		return Armor.actionName(self, action, hero)
	end
end

function ClassArmor:status(): string?
	return J.Messages.format("%.0f%%", math.floor(self.charge))
end

-- the WndBag.ItemSelector of the transfer window
local function transferSelector(self: any, hero: any): any
	local Messages = J.Messages
	local selector = {}
	function selector.textPrompt(_: any): string
		return Messages.get(ClassArmor, "transfer_prompt")
	end
	function selector.itemSelectable(_: any, item: any): boolean
		return Class.isA(item, Armor)
	end
	function selector.onSelect(_: any, item: any)
		if item == nil or item == self then
			return
		end

		local armor = item
		armor:detach(hero.belongings.backpack)
		if hero.belongings._armor == armor then
			hero.belongings._armor = nil
			if Class.isA(hero.sprite, J.HeroSprite) then
				hero.sprite:updateArmor()
			end
		end
		self:level(armor:trueLevel())
		self.tier = armor.tier
		self.augment = armor.augment
		self.cursed = armor.cursed
		self.curseInfusionBonus = armor.curseInfusionBonus
		self.masteryPotionBonus = armor.masteryPotionBonus
		if armor:checkSeal() ~= nil then
			self:inscribe(armor.glyph)
			self.seal = armor:checkSeal()
		elseif self:checkSeal() ~= nil then
			--automates the process of detaching the seal manually
			-- and re-affixing it to the new armor
			if self.seal:level() > 0 then
				local newLevel = self:trueLevel() + 1
				self:level(newLevel)
				J.Badges.validateItemLevelAquired(self)
			end

			--if both source and destination armor have glyphs
			-- we assume the player wants the glyph on the destination armor
			-- they can always manually detach first if they don't.
			-- otherwise we automate glyph transfer just like upgrades
			-- the original's empty branch
			-- selene: allow(empty_if)
			if armor.glyph == nil and self.seal:canTransferGlyph() then
				--do nothing, keep our glyph
			else
				self:inscribe(armor.glyph)
				self.seal:setGlyph(nil)
			end
		else
			self:inscribe(armor.glyph)
		end

		if armor.levelKnown and armor.cursedKnown then
			self:identify()
		else
			self.levelKnown = armor.levelKnown
			self.cursedKnown = true
		end

		J.GLog.p(Messages.get(ClassArmor, "transfer_complete"))
		hero.sprite:operate(hero.pos)
		hero.sprite:emitter():burst(J.Speck.factory(J.Speck.CROWN), 12)
		J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE)
		hero:spend(J.Actor.TICK)
		hero:busy()
	end
	return selector
end

function ClassArmor:execute(hero: any, action: string?)
	Armor.execute(self, hero, action)
	if action == nil then
		return
	end

	local Messages = J.Messages
	local GLog = J.GLog
	if action == AC_ABILITY then
		if hero.armorAbility == nil then
			local WndChooseAbility = J.WndChooseAbility
			J.GameScene.show(Class.make(WndChooseAbility, nil, self, hero))
		elseif not self:isEquipped(hero) then
			self.usesTargeting = false
			GLog.w(Messages.get(self, "not_equipped"))
		elseif self.charge < hero.armorAbility:chargeUse(hero) then
			self.usesTargeting = false
			GLog.w(Messages.get(self, "low_charge"))
		else
			self.usesTargeting = hero.armorAbility:useTargeting()
			hero.armorAbility:use(self, hero)
		end
	elseif action == AC_TRANSFER then
		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.ItemSprite, J.ItemSpriteSheet.CROWN),
			Messages.get(ClassArmor, "transfer_title"),
			Messages.get(ClassArmor, "transfer_desc"),
			Messages.get(ClassArmor, "transfer_prompt"),
			Messages.get(ClassArmor, "transfer_cancel")
		)
		wnd.onSelect = function(_this: any, index: number)
			if index == 0 then
				J.GameScene.selectItem(transferSelector(self, hero))
			end
		end
		J.GameScene.show(wnd)
	end
end

function ClassArmor:desc(): string
	local desc = Armor.desc(self)

	local Dungeon = J.Dungeon
	local Messages = J.Messages
	if Dungeon.hero ~= nil and Dungeon.hero.belongings:contains(self) then
		local ability = Dungeon.hero.armorAbility
		if ability ~= nil then
			desc ..= "\n\n" .. ability:shortDesc()
			local chargeUse = ability:chargeUse(Dungeon.hero)
			--trinity has variable charge cost
			if not Class.isA(ability, J.Trinity) then
				desc ..= " " .. Messages.get(self, "charge_use", Messages.decimalFormat("#.##", chargeUse))
			end
		else
			desc ..= "\n\n" .. "_" .. Messages.get(self, "no_ability") .. "_"
		end
	end

	return desc
end

function ClassArmor:value(): number
	return 0
end

-- ---------- Charger ----------

local Buff = J.Buff
local Charger = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.ClassArmor$Charger", Buff))
ClassArmor.Charger = Charger

-- new Charger(): `armor` is ClassArmor.this
function Charger:init(armor: any)
	Buff.init(self)
	self.armor = armor
end

function Charger:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		--if we're loading in and the hero has partially spent a turn, delay for 1 turn
		if Class.isA(target, J.Hero) and J.Dungeon.hero == nil and self:cooldown() == 0 and target:cooldown() > 0 then
			self:spend(J.Actor.TICK)
		end
		return true
	end
	return false
end

function Charger:act(): boolean
	if J.Regeneration.regenOn() then
		local chargeGain = f32(100 / f32(500)) --500 turns to full charge
		local RingOfEnergy = J.RingOfEnergy
		chargeGain = f32(chargeGain * RingOfEnergy.rechargeSpeedMultiplier(self.target))
		self.armor.charge = f32(self.armor.charge + chargeGain)
		J.Item.updateQuickslot()
		if self.armor.charge > 100 then
			self.armor.charge = 100
		end
	end
	self:spend(J.Actor.TICK)
	return true
end

return ClassArmor
