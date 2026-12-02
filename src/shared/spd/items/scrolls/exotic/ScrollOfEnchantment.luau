-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfEnchantment.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field initializer's anonymous WndBag.ItemSelector is made per scroll in init. The anonymous
-- WndOptions of confirmCancelation is made with Class.makeWith. The static nested windows
-- WndEnchantSelect, WndGlyphSelect and WndConfirmCancel extend WndOptions, which is not this
-- module's superclass: they are made by the static initializer. Their constructors with no
-- arguments (used by PixelScene.restoreWindows) are the same init called with none.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticScroll = J.ExoticScroll
local ScrollOfEnchantment =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfEnchantment", ExoticScroll)

ScrollOfEnchantment.identifiedByUse = false

function ScrollOfEnchantment:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_ENCHANT

	self.unique = true

	self.talentFactor = 2

	local selector = Class.make(J.WndBag.ItemSelector)
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(ScrollOfEnchantment, "inv_title")
	end
	selector.preferredBag = function(_s: any): any
		return J.Belongings.Backpack
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return ScrollOfEnchantment.enchantable(item)
	end
	selector.onSelect = function(_s: any, item: any)
		ScrollOfEnchantment.onItemSelect(item)
	end
	self.itemSelector = selector
end

function ScrollOfEnchantment:doRead()
	local Item = J.Item
	if not self:isKnown() then
		self:identify()
		Item.curItem = self:detach(Item.curUser.belongings.backpack)
		ScrollOfEnchantment.identifiedByUse = true
	else
		ScrollOfEnchantment.identifiedByUse = false
	end

	J.GameScene.selectItem(self.itemSelector)
end

function ScrollOfEnchantment.enchantable(item: any): boolean
	return (Class.isA(item, J.Weapon) or Class.isA(item, J.Armor))
		and (item:isUpgradable() or Class.isA(item, J.SpiritBow))
end

function ScrollOfEnchantment:confirmCancelation()
	local Messages = J.Messages
	local InventoryScroll = J.InventoryScroll
	local this = self
	J.GameScene.show(
		Class.makeWith(
			J.WndOptions,
			{
				onSelect = function(_w: any, index: number)
					if index == 0 then
						J.Item.curUser:spendAndNext(J.Scroll.TIME_TO_READ)
						ScrollOfEnchantment.identifiedByUse = false
					elseif index == 1 then
						J.GameScene.selectItem(this.itemSelector)
					end
				end,
				onBackPressed = function(_w: any) end,
			},
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:name()),
			Messages.get(InventoryScroll, "warning"),
			Messages.get(InventoryScroll, "yes"),
			Messages.get(InventoryScroll, "no")
		)
	)
end

-- itemSelector.onSelect(item)
function ScrollOfEnchantment.onItemSelect(item: any)
	local Item = J.Item
	local curUser = Item.curUser
	local GameScene = J.GameScene

	if Class.isA(item, J.Weapon) then
		if not ScrollOfEnchantment.identifiedByUse then
			Item.curItem:detach(curUser.belongings.backpack)
		end
		ScrollOfEnchantment.identifiedByUse = false

		local Enchantment = J.Weapon.Enchantment
		local enchants = J.JArray.new(3, nil)

		local existing = if item.enchantment ~= nil then Class.of(item.enchantment) else nil
		enchants[0] = Enchantment.randomCommon(existing)
		enchants[1] = Enchantment.randomUncommon(existing)
		enchants[2] = Enchantment.random(existing, Class.of(enchants[0]), Class.of(enchants[1]))

		GameScene.show(Class.make(ScrollOfEnchantment.WndEnchantSelect, item, enchants[0], enchants[1], enchants[2]))
	elseif Class.isA(item, J.Armor) then
		if not ScrollOfEnchantment.identifiedByUse then
			Item.curItem:detach(curUser.belongings.backpack)
		end
		ScrollOfEnchantment.identifiedByUse = false

		local Glyph = J.Armor.Glyph
		local glyphs = J.JArray.new(3, nil)

		local existing = if item.glyph ~= nil then Class.of(item.glyph) else nil
		glyphs[0] = Glyph.randomCommon(existing)
		glyphs[1] = Glyph.randomUncommon(existing)
		glyphs[2] = Glyph.random(existing, Class.of(glyphs[0]), Class.of(glyphs[1]))

		GameScene.show(Class.make(ScrollOfEnchantment.WndGlyphSelect, item, glyphs[0], glyphs[1], glyphs[2]))
	elseif ScrollOfEnchantment.identifiedByUse then
		Item.curItem:confirmCancelation()
	end
end

-- ---------- WndEnchantSelect, WndGlyphSelect, WndConfirmCancel ----------

function ScrollOfEnchantment.__clinit()
	local WndOptions = J.WndOptions

	local function titleSprite(): any
		return Class.make(J.ItemSprite, Class.make(ScrollOfEnchantment))
	end
	local function titleName(): string
		return J.Messages.titleCase(Class.make(ScrollOfEnchantment):name())
	end

	local WndEnchantSelect = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfEnchantment$WndEnchantSelect",
		WndOptions
	)
	ScrollOfEnchantment.WndEnchantSelect = WndEnchantSelect
	local WndGlyphSelect = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfEnchantment$WndGlyphSelect",
		WndOptions
	)
	ScrollOfEnchantment.WndGlyphSelect = WndGlyphSelect
	local WndConfirmCancel = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfEnchantment$WndConfirmCancel",
		WndOptions
	)
	ScrollOfEnchantment.WndConfirmCancel = WndConfirmCancel

	WndEnchantSelect.wep = nil :: any
	WndEnchantSelect.enchantments = nil :: any

	--the constructor with no arguments is used in PixelScene.restoreWindows
	function WndEnchantSelect:init(...: any)
		local wep, ench1, ench2, ench3
		if select("#", ...) == 0 then
			local e = WndEnchantSelect.enchantments
			wep, ench1, ench2, ench3 = WndEnchantSelect.wep, e[0], e[1], e[2]
		else
			wep, ench1, ench2, ench3 = ...
		end
		local Messages = J.Messages
		WndOptions.init(
			self,
			titleSprite(),
			titleName(),
			Messages.get(ScrollOfEnchantment, "weapon"),
			ench1:name(),
			ench2:name(),
			ench3:name(),
			Messages.get(ScrollOfEnchantment, "cancel")
		)

		WndEnchantSelect.wep = wep
		local enchantments = J.JArray.new(3, nil)
		enchantments[0] = ench1
		enchantments[1] = ench2
		enchantments[2] = ench3
		WndEnchantSelect.enchantments = enchantments

		WndGlyphSelect.arm = nil
	end

	function WndEnchantSelect:onSelect(index: number)
		if index < 3 then
			local wep = WndEnchantSelect.wep
			wep:enchant(WndEnchantSelect.enchantments[index])
			J.GLog.p(J.Messages.get(J.StoneOfEnchantment, "weapon"))
			J.Item.curItem:readAnimation()

			J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
			J.Enchanting.show(J.Item.curUser, wep)
		else
			J.GameScene.show(Class.make(WndConfirmCancel))
		end
	end

	function WndEnchantSelect:hasInfo(index: number): boolean
		return index < 3
	end

	function WndEnchantSelect:onInfo(index: number)
		local e = WndEnchantSelect.enchantments[index]
		J.GameScene.show(
			Class.make(J.WndTitledMessage, J.Icons.get(J.Icons.INFO), J.Messages.titleCase(e:name()), e:desc())
		)
	end

	function WndEnchantSelect:onBackPressed()
		--do nothing, reader has to cancel
	end

	WndGlyphSelect.arm = nil :: any
	WndGlyphSelect.glyphs = nil :: any

	--the constructor with no arguments is used in PixelScene.restoreWindows
	function WndGlyphSelect:init(...: any)
		local arm, glyph1, glyph2, glyph3
		if select("#", ...) == 0 then
			local g = WndGlyphSelect.glyphs
			arm, glyph1, glyph2, glyph3 = WndGlyphSelect.arm, g[0], g[1], g[2]
		else
			arm, glyph1, glyph2, glyph3 = ...
		end
		local Messages = J.Messages
		WndOptions.init(
			self,
			titleSprite(),
			titleName(),
			Messages.get(ScrollOfEnchantment, "armor"),
			glyph1:name(),
			glyph2:name(),
			glyph3:name(),
			Messages.get(ScrollOfEnchantment, "cancel")
		)

		WndGlyphSelect.arm = arm
		local glyphs = J.JArray.new(3, nil)
		glyphs[0] = glyph1
		glyphs[1] = glyph2
		glyphs[2] = glyph3
		WndGlyphSelect.glyphs = glyphs

		WndEnchantSelect.wep = nil
	end

	function WndGlyphSelect:onSelect(index: number)
		if index < 3 then
			local arm = WndGlyphSelect.arm
			arm:inscribe(WndGlyphSelect.glyphs[index])
			J.GLog.p(J.Messages.get(J.StoneOfEnchantment, "armor"))
			J.Item.curItem:readAnimation()

			J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
			J.Enchanting.show(J.Item.curUser, arm)
		else
			J.GameScene.show(Class.make(WndConfirmCancel))
		end
	end

	function WndGlyphSelect:hasInfo(index: number): boolean
		return index < 3
	end

	function WndGlyphSelect:onInfo(index: number)
		local g = WndGlyphSelect.glyphs[index]
		J.GameScene.show(
			Class.make(J.WndTitledMessage, J.Icons.get(J.Icons.INFO), J.Messages.titleCase(g:name()), g:desc())
		)
	end

	function WndGlyphSelect:onBackPressed()
		--do nothing, reader has to cancel
	end

	function WndConfirmCancel:init()
		local Messages = J.Messages
		WndOptions.init(
			self,
			titleSprite(),
			titleName(),
			Messages.get(ScrollOfEnchantment, "cancel_warn"),
			Messages.get(ScrollOfEnchantment, "cancel_warn_yes"),
			Messages.get(ScrollOfEnchantment, "cancel_warn_no")
		)
	end

	function WndConfirmCancel:onSelect(index: number)
		WndOptions.onSelect(self, index)
		if index == 1 then
			if WndEnchantSelect.wep ~= nil then
				J.GameScene.show(Class.make(WndEnchantSelect))
			else
				J.GameScene.show(Class.make(WndGlyphSelect))
			end
		else
			WndEnchantSelect.wep = nil
			WndEnchantSelect.enchantments = nil
			WndGlyphSelect.arm = nil
			WndGlyphSelect.glyphs = nil
		end
	end

	function WndConfirmCancel:onBackPressed()
		--do nothing
	end
end

return ScrollOfEnchantment
