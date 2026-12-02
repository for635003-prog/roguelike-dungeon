-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/cleric/Trinity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private fields bodyForm, mindForm and spiritForm are plain fields (the nested windows set them,
-- as Java's nested classes may). WndUseTrinity is a non-static inner class: its init takes the
-- Trinity first (Trinity.this) and it is marked with Class.inner. The anonymous RedButton, ItemButton,
-- WornShortsword and ClothArmor subclasses are instances with their overridden method set on them.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local Trinity = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.Trinity", ArmorAbility)

local WndTitledMessage = J.WndTitledMessage
local WndUseTrinity = Class.inner(
	Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.Trinity$WndUseTrinity",
		WndTitledMessage
	)
)
Trinity.WndUseTrinity = WndUseTrinity

local WndItemtypeSelect = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.Trinity$WndItemtypeSelect",
	WndTitledMessage
)
Trinity.WndItemtypeSelect = WndItemtypeSelect

local WndItemConfirm = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.Trinity$WndItemConfirm",
	WndTitledMessage
)
Trinity.WndItemConfirm = WndItemConfirm

function Trinity:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 25

	self.bodyForm = nil
	self.mindForm = nil
	self.spiritForm = nil
end

function Trinity:activate(armor: any, _hero: any, _target: number?)
	if self.bodyForm == nil and self.mindForm == nil and self.spiritForm == nil then
		J.GLog.w(J.Messages.get(self, "no_imbue"))
	else
		J.GameScene.show(Class.make(WndUseTrinity, self, armor))
	end
end

function Trinity:targetedPos(user: any, dst: number): number
	if self.mindForm ~= nil then
		return self.mindForm:targetingPos(user, dst)
	end
	return ArmorAbility.targetedPos(self, user, dst)
end

-- ---------- WndUseTrinity ----------

function WndUseTrinity:init(trinity: any, armor: any)
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Buff = J.Buff
	local RedButton = J.RedButton
	local ItemSprite = J.ItemSprite
	local Weapon = J.Weapon
	local Armor = J.Armor
	local Sample = J.Sample
	local Sounds = J.Assets.Sounds

	WndTitledMessage.init(
		self,
		Class.make(J.HeroIcon, trinity),
		Messages.titleCase(trinity:name()),
		Messages.get(WndUseTrinity, "text")
	)

	local top = self.height

	if trinity.bodyForm ~= nil then
		local bodyForm = trinity.bodyForm
		local btnBody = nil
		if Class.isA(bodyForm, Weapon.Enchantment) then
			btnBody = Class.make(
				RedButton,
				Messages.get(WndUseTrinity, "body", Messages.titleCase(bodyForm:name()))
					.. " "
					.. Trinity.trinityItemUseText(Class.of(bodyForm)),
				6
			)
			btnBody.onClick = function(_btn: any)
				if
					Dungeon.hero.belongings:weapon() ~= nil
					and Dungeon.hero.belongings:weapon().enchantment ~= nil
					and Class.of(Dungeon.hero.belongings:weapon().enchantment) == Class.of(bodyForm)
				then
					GLog.w(Messages.get(Trinity, "no_duplicate"))
					self:hide()
				else
					local BodyForm = J.BodyForm
					Buff.prolong(Dungeon.hero, BodyForm.BodyFormBuff, BodyForm.duration()):setEffect(bodyForm)

					--Crystal is set to 30-60% durability (~10-20 melee weapon uses) based on talent tier
					if Class.isA(bodyForm, J.Crystal) then
						bodyForm:setDurability(f32(BodyForm.duration() * f32(1.5)))
					end

					Sample.INSTANCE:play(Sounds.TELEPORT)
					local w = Class.make(J.WornShortsword)
					if Dungeon.hero.belongings:weapon() ~= nil then
						w.image = Dungeon.hero.belongings:weapon().image
					end
					w:enchant(bodyForm)
					J.Enchanting.show(Dungeon.hero, w)
					Dungeon.hero.sprite:operate(Dungeon.hero.pos)
					Dungeon.hero:spendAndNext(1)
					armor.charge = f32(armor.charge - Trinity.trinityChargeUsePerEffect(Class.of(bodyForm)))
					armor:updateQuickslot()
					J.Invisibility.dispel()
					self:hide()
				end
			end
			if Dungeon.hero.belongings:weapon() ~= nil then
				btnBody:icon(Class.make(ItemSprite, Dungeon.hero.belongings:weapon().image, bodyForm:glowing()))
			else
				btnBody:icon(Class.make(ItemSprite, J.ItemSpriteSheet.WORN_SHORTSWORD, bodyForm:glowing()))
			end
		elseif Class.isA(bodyForm, Armor.Glyph) then
			btnBody = Class.make(
				RedButton,
				Messages.get(WndUseTrinity, "body", Messages.titleCase(bodyForm:name()))
					.. " "
					.. Trinity.trinityItemUseText(Class.of(bodyForm)),
				6
			)
			btnBody.onClick = function(_btn: any)
				if
					Dungeon.hero.belongings:armor() ~= nil
					and Dungeon.hero.belongings:armor().glyph ~= nil
					and Class.of(Dungeon.hero.belongings:armor().glyph) == Class.of(bodyForm)
				then
					GLog.w(Messages.get(Trinity, "no_duplicate"))
					self:hide()
				else
					local BodyForm = J.BodyForm
					Buff.prolong(Dungeon.hero, BodyForm.BodyFormBuff, BodyForm.duration()):setEffect(bodyForm)
					Sample.INSTANCE:play(Sounds.TELEPORT)
					local a = Class.make(J.ClothArmor)
					if Dungeon.hero.belongings:armor() ~= nil then
						a.image = Dungeon.hero.belongings:armor().image
					end
					a:inscribe(bodyForm)
					J.Enchanting.show(Dungeon.hero, a)
					Dungeon.hero.sprite:operate(Dungeon.hero.pos)
					Dungeon.hero:spendAndNext(1)
					armor.charge = f32(armor.charge - Trinity.trinityChargeUsePerEffect(Class.of(bodyForm)))
					armor:updateQuickslot()
					J.Invisibility.dispel()
					self:hide()
				end
			end
			if Dungeon.hero.belongings:armor() ~= nil then
				btnBody:icon(Class.make(ItemSprite, Dungeon.hero.belongings:armor().image, bodyForm:glowing()))
			else
				btnBody:icon(Class.make(ItemSprite, J.ItemSpriteSheet.ARMOR_CLOTH, bodyForm:glowing()))
			end
		end
		btnBody.multiline = true
		btnBody:setSize(self.width, 100) --for text layout
		btnBody:setRect(0, top + 2, self.width, btnBody:reqHeight())
		self:add(btnBody)
		top = Jm.toInt(btnBody:bottom())

		btnBody:enable(
			Dungeon.hero:buff(J.MagicImmune) == nil
				and armor.charge >= Trinity.trinityChargeUsePerEffect(Class.of(bodyForm))
		)
	end

	if trinity.mindForm ~= nil then
		local mindForm = trinity.mindForm
		local btnMind = Class.make(
			RedButton,
			Messages.get(WndUseTrinity, "mind", Messages.titleCase(mindForm:name()))
				.. " "
				.. Trinity.trinityItemUseText(Class.of(mindForm)),
			6
		)
		btnMind.onClick = function(_btn: any)
			self:hide()
			local mindEffect = Class.make(J.MindForm.targetSelector)
			mindEffect:setEffect(mindForm)
			J.GameScene.selectCell(mindEffect)
			Sample.INSTANCE:play(Sounds.TELEPORT)
			J.Enchanting.show(Dungeon.hero, mindForm)
			Dungeon.hero.sprite:operate(Dungeon.hero.pos)

			if mindForm.usesTargeting and Dungeon.quickslot:contains(armor) then
				J.QuickSlotButton.useTargeting(Dungeon.quickslot:getSlot(armor))
			end
		end
		btnMind:icon(Class.make(ItemSprite, mindForm))
		btnMind.multiline = true
		btnMind:setSize(self.width, 100) --for text layout
		btnMind:setRect(0, top + 2, self.width, btnMind:reqHeight())
		self:add(btnMind)
		top = Jm.toInt(btnMind:bottom())

		btnMind:enable(armor.charge >= Trinity.trinityChargeUsePerEffect(Class.of(mindForm)))
		if Class.isA(mindForm, J.Wand) and Dungeon.hero:buff(J.MagicImmune) ~= nil then
			btnMind:enable(false)
		end
	end

	if trinity.spiritForm ~= nil then
		local spiritForm = trinity.spiritForm
		local btnSpirit = Class.make(
			RedButton,
			Messages.get(WndUseTrinity, "spirit", Messages.titleCase(spiritForm:name()))
				.. " "
				.. Trinity.trinityItemUseText(Class.of(spiritForm)),
			6
		)
		btnSpirit.onClick = function(_btn: any)
			local belongings = Dungeon.hero.belongings
			if
				(belongings:ring() ~= nil and Class.of(belongings:ring()) == Class.of(spiritForm))
				or (belongings:misc() ~= nil and Class.of(belongings:misc()) == Class.of(spiritForm))
				or (belongings:artifact() ~= nil and Class.of(belongings:artifact()) == Class.of(spiritForm))
			then
				GLog.w(Messages.get(Trinity, "no_duplicate"))
				self:hide()
				return
			end
			J.Invisibility.dispel()
			--Rings and the Chalice specifically get their passive effects for 20 turns
			if Class.isA(spiritForm, J.Ring) or Class.isA(spiritForm, J.ChaliceOfBlood) then
				local SpiritFormBuff = J.SpiritForm.SpiritFormBuff
				Buff.prolong(Dungeon.hero, SpiritFormBuff, SpiritFormBuff.DURATION):setEffect(spiritForm)
				Dungeon.hero:spendAndNext(1)
			else
				J.SpiritForm.applyActiveArtifactEffect(armor, spiritForm)
				--turn spending is handled within the application of the artifact effect
			end
			Sample.INSTANCE:play(Sounds.TELEPORT)
			J.Enchanting.show(Dungeon.hero, spiritForm)
			Dungeon.hero.sprite:operate(Dungeon.hero.pos)
			armor.charge = f32(armor.charge - Trinity.trinityChargeUsePerEffect(Class.of(spiritForm)))
			armor:updateQuickslot()
			self:hide()
		end
		if Class.isA(spiritForm, J.Artifact) then
			spiritForm:resetForTrinity(J.SpiritForm.artifactLevel())
		end

		btnSpirit:icon(Class.make(ItemSprite, spiritForm))
		btnSpirit.multiline = true
		btnSpirit:setSize(self.width, 100) --for text layout
		btnSpirit:setRect(0, top + 2, self.width, btnSpirit:reqHeight())
		self:add(btnSpirit)
		top = Jm.toInt(btnSpirit:bottom())

		btnSpirit:enable(
			Dungeon.hero:buff(J.MagicImmune) == nil
				and armor.charge >= Trinity.trinityChargeUsePerEffect(Class.of(spiritForm))
		)
	end

	self:resize(self.width, top)
end

local BODY = "body_form"
local MIND = "mind_form"
local SPIRIT = "spirit_form"

function Trinity:storeInBundle(bundle: any)
	ArmorAbility.storeInBundle(self, bundle)
	if self.bodyForm ~= nil then
		bundle:put(BODY, self.bodyForm)
	end
	if self.mindForm ~= nil then
		bundle:put(MIND, self.mindForm)
	end
	if self.spiritForm ~= nil then
		bundle:put(SPIRIT, self.spiritForm)
	end
end

function Trinity:restoreFromBundle(bundle: any)
	ArmorAbility.restoreFromBundle(self, bundle)
	if bundle:contains(BODY) then
		self.bodyForm = bundle:get(BODY)
	end
	if bundle:contains(MIND) then
		self.mindForm = bundle:get(MIND)
	end
	if bundle:contains(SPIRIT) then
		self.spiritForm = bundle:get(SPIRIT)
	end
end

function Trinity:icon(): number
	return J.HeroIcon.TRINITY
end

function Trinity:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.BODY_FORM, Talent.MIND_FORM, Talent.SPIRIT_FORM, Talent.HEROIC_ENERGY)
end

-- ---------- WndItemtypeSelect ----------

--probably want a callback here?
function WndItemtypeSelect:init(tome: any, spell: any)
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local Catalog = J.Catalog
	local Statistics = J.Statistics
	local Reflection = J.Reflection

	WndTitledMessage.init(
		self,
		Class.make(J.HeroIcon, spell),
		Messages.titleCase(spell:name()),
		Messages.get(WndItemtypeSelect, "text")
	)

	--start by filtering and sorting
	local discoveredClasses = Class.make(J.ArrayList)
	local function discovered(catalog: any)
		for _, cls in catalog:items() do
			if Statistics.itemTypesDiscovered:contains(cls) then
				discoveredClasses:add(cls)
			end
		end
	end
	if spell == J.BodyForm.INSTANCE then
		discovered(Catalog.ENCHANTMENTS)
		discovered(Catalog.GLYPHS)
	elseif spell == J.MindForm.INSTANCE then
		discovered(Catalog.WANDS)
		discovered(Catalog.THROWN_WEAPONS)
		discovered(Catalog.TIPPED_DARTS)
	elseif spell == J.SpiritForm.INSTANCE then
		discovered(Catalog.RINGS)
		for _, cls in Catalog.ARTIFACTS:items() do
			if Statistics.itemTypesDiscovered:contains(cls) then
				discoveredClasses:add(cls)
			end
			--no tome specifically
			discoveredClasses:remove(J.HolyTome)
		end
	end

	local options = Class.make(J.ArrayList)
	for _, cls in discoveredClasses do
		if Class.extends(cls, J.Weapon.Enchantment) then
			local w = Class.make(J.WornShortsword)
			w.name = function(this: any): string
				--for button tooltips
				return this.enchantment:name()
			end
			if Dungeon.hero.belongings:weapon() ~= nil then
				w.image = Dungeon.hero.belongings:weapon().image
			end
			w:enchant(Reflection.newInstance(cls))
			w.cursedKnown = true
			options:add(w)
		elseif Class.extends(cls, J.Armor.Glyph) then
			local a = Class.make(J.ClothArmor)
			a.name = function(this: any): string
				--for button tooltips
				return this.glyph:name()
			end
			if Dungeon.hero.belongings:armor() ~= nil then
				a.image = Dungeon.hero.belongings:armor().image
			end
			a:inscribe(Reflection.newInstance(cls))
			a.cursedKnown = true
			options:add(a)
		else
			options:add(Reflection.newInstance(cls))
		end
	end

	local top = self.height + 2
	local left = 0

	for _, item in options do
		local btn = Class.make(J.ItemButton)
		btn.onClick = function(_btn: any)
			J.GameScene.show(Class.make(WndItemConfirm, self, item, tome, spell))
		end
		btn:item(item)
		btn:slot():textVisible(false)
		btn:setRect(left, top, 19, 19)
		self:add(btn)

		left += 20
		if left >= self.width - 19 then
			top += 20
			left = 0
		end
	end

	if left > 0 then
		top += 20
		left = 0
	end

	self:resize(self.width, top)
end

-- ---------- WndItemConfirm ----------

local function getName(item: any): string
	if Class.isA(item, J.MeleeWeapon) then
		return item.enchantment:name()
	elseif Class.isA(item, J.Armor) then
		return item.glyph:name()
	end
	return item:name()
end

local function getText(item: any): string
	if Class.isA(item, J.MeleeWeapon) then
		return item.enchantment:desc() .. "\n\n" .. Trinity.trinityItemUseText(Class.of(item.enchantment))
	elseif Class.isA(item, J.Armor) then
		return item.glyph:desc() .. "\n\n" .. Trinity.trinityItemUseText(Class.of(item.glyph))
	else
		return item:desc() .. "\n\n" .. Trinity.trinityItemUseText(Class.of(item))
	end
end

function WndItemConfirm:init(parentWnd: any, item: any, tome: any, spell: any)
	local Messages = J.Messages
	local Dungeon = J.Dungeon

	WndTitledMessage.init(self, Class.make(J.ItemSprite, item), Messages.titleCase(getName(item)), getText(item))

	local text
	if spell == J.BodyForm.INSTANCE then
		text = Messages.get(self, "body")
	elseif spell == J.MindForm.INSTANCE then
		text = Messages.get(self, "mind")
	else
		text = Messages.get(self, "spirit")
	end

	local btnConfirm = Class.make(J.RedButton, text)
	btnConfirm.onClick = function(_btn: any)
		parentWnd:hide()
		self:hide()

		local trinity = Dungeon.hero.armorAbility
		if Class.isA(item, J.MeleeWeapon) then
			trinity.bodyForm = item.enchantment
		elseif Class.isA(item, J.Armor) then
			trinity.bodyForm = item.glyph
		elseif Class.isA(item, J.Wand) or Class.isA(item, J.MissileWeapon) then
			trinity.mindForm = item
		else
			trinity.spiritForm = item
		end
		spell:onSpellCast(tome, Dungeon.hero)

		Dungeon.hero.sprite:operate(Dungeon.hero.pos)
		J.Enchanting.show(Dungeon.hero, item)
		J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
	end
	btnConfirm:setRect(0, self.height + 2, self.width, 16)
	self:add(btnConfirm)

	self:resize(self.width, Jm.toInt(btnConfirm:bottom()))
end

-- ---------- the statics ----------

-- whether a class is one of the rare enchantments or glyphs
-- (Enchantment's and Glyph's static class tables are filled on first use: tables() fills them)
local function isRare(cls: any): boolean
	J.Weapon.Enchantment.tables()
	J.Armor.Glyph.tables()
	for _, ench in J.Weapon.Enchantment.rare do
		if ench == cls then
			return true
		end
	end
	for _, glyph in J.Armor.Glyph.rare do
		if glyph == cls then
			return true
		end
	end
	return false
end

function Trinity.trinityItemUseText(cls: any): string
	local Messages = J.Messages
	local chargeUse = Trinity.trinityChargeUsePerEffect(cls)
	if Class.extends(cls, J.Weapon.Enchantment) or Class.extends(cls, J.Armor.Glyph) then
		if isRare(cls) then
			return Messages.get(
				Trinity,
				"rare_ench_glyph_use",
				J.BodyForm.duration(),
				Messages.decimalFormat("#.##", chargeUse)
			)
		end
		return Messages.get(Trinity, "ench_glyph_use", J.BodyForm.duration(), Messages.decimalFormat("#.##", chargeUse))
	end
	if Class.extends(cls, J.MissileWeapon) then
		return Messages.get(Trinity, "thrown_use", J.MindForm.itemLevel(), Messages.decimalFormat("#.##", chargeUse))
	end
	if Class.extends(cls, J.Wand) then
		if cls == J.WandOfFireblast or cls == J.WandOfRegrowth then
			return Messages.get(
				Trinity,
				"wand_multi_use",
				J.MindForm.itemLevel(),
				Messages.decimalFormat("#.##", chargeUse)
			)
		end
		return Messages.get(Trinity, "wand_use", J.MindForm.itemLevel(), Messages.decimalFormat("#.##", chargeUse))
	end
	if Class.extends(cls, J.Ring) then
		return Messages.get(Trinity, "ring_use", J.SpiritForm.ringLevel(), Messages.decimalFormat("#.##", chargeUse))
	end
	if Class.extends(cls, J.Artifact) then
		return Messages.get(
			Trinity,
			Class.simpleName(cls) .. "_use",
			J.SpiritForm.artifactLevel(),
			Messages.decimalFormat("#.##", chargeUse)
		)
	end
	return "error!"
end

function Trinity.trinityChargeUsePerEffect(cls: any): number
	local Dungeon = J.Dungeon
	local chargeUse = Dungeon.hero.armorAbility:chargeUse(Dungeon.hero)
	if Class.extends(cls, J.Weapon.Enchantment) or Class.extends(cls, J.Armor.Glyph) then
		if isRare(cls) then
			return f32(2 * chargeUse) --50 charge
		end
	end
	if cls == J.WandOfFireblast or cls == J.WandOfRegrowth then
		return f32(2 * chargeUse)
	end
	if Class.extends(cls, J.Artifact) then
		if cls == J.DriedRose or cls == J.UnstableSpellbook or cls == J.SkeletonKey then
			return f32(2 * chargeUse) --50 charge
		end
		if cls == J.EtherealChains or cls == J.TalismanOfForesight or cls == J.TimekeepersHourglass then
			return f32(f32(1.4) * chargeUse) --35 charge
		end
	end
	--all other effects are standard charge use, 25 at base
	return chargeUse
end

return Trinity
