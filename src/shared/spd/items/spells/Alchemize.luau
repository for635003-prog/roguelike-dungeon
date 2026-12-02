-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/Alchemize.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Ported with ShopRoom, which sells it; the other spells come with their package. The private
-- static itemSelector (an anonymous WndBag.ItemSelector) is Alchemize.getItemSelector(), made on
-- first use. The static nested WndAlchemizeItem extends WndInfoItem, so its class is made by the
-- static initializer, as ScrollOfDivination's window; its anonymous RedButtons and WndOptions are
-- objects of their classes with their overrides assigned, as WndTradeItem's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Spell = J.Spell
local Alchemize = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.Alchemize", Spell)

local OUT_QUANTITY = 8

function Alchemize:init()
	Spell.init(self)
	self._image = J.ItemSpriteSheet.ALCHEMIZE or 0

	self.talentChance = Jm.f32(1 / OUT_QUANTITY)
end

local parentWnd: any = nil

function Alchemize:onCast(_hero: any)
	parentWnd = J.GameScene.selectItem(Alchemize.getItemSelector())
end

function Alchemize:value(): number
	--lower value, as it's very cheap to make (and also sold at shops)
	return Jm.toInt(Jm.f32(20 * Jm.f32(self._quantity / OUT_QUANTITY)))
end

function Alchemize:energyVal(): number
	return Jm.toInt(Jm.f32(4 * Jm.f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- Alchemize.Recipe ----------

local BaseRecipe = J.Recipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.Alchemize$Recipe", BaseRecipe)
Alchemize.Recipe = Recipe

function Recipe:testIngredients(ingredients: any): boolean
	if ingredients:size() ~= 2 then
		return false
	end

	local Seed, Runestone = J.Plant.Seed, J.Runestone
	if Class.isA(ingredients:get(0), Seed) and Class.isA(ingredients:get(1), Runestone) then
		return true
	end

	if Class.isA(ingredients:get(0), Runestone) and Class.isA(ingredients:get(1), Seed) then
		return true
	end

	return false
end

function Recipe:cost(_ingredients: any): number
	return 2
end

function Recipe:brew(ingredients: any): any
	ingredients:get(0):quantity(ingredients:get(0):quantity() - 1)
	ingredients:get(1):quantity(ingredients:get(1):quantity() - 1)
	return self:sampleOutput(nil)
end

function Recipe:sampleOutput(_ingredients: any): any
	return Class.make(Alchemize):quantity(OUT_QUANTITY)
end

-- ---------- the static itemSelector ----------

-- Shopkeeper.canSell(item)
local function canSell(item: any): boolean
	return J.Shopkeeper.canSell(item)
end

local itemSelector: any = nil

-- private static WndBag.ItemSelector itemSelector, made on first use
function Alchemize.getItemSelector(): any
	if itemSelector ~= nil then
		return itemSelector
	end
	local selector = Class.make(J.WndBag.ItemSelector)
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(Alchemize, "prompt")
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return not Class.isA(item, Alchemize) and (canSell(item) or item:energyVal() > 0)
	end
	selector.onSelect = function(_s: any, item: any)
		if item ~= nil then
			if parentWnd ~= nil then
				parentWnd = J.GameScene.selectItem(selector)
			end
			J.GameScene.show(Class.make(Alchemize.WndAlchemizeItem, item, parentWnd))
		end
	end
	itemSelector = selector
	return selector
end

-- ---------- Alchemize.WndAlchemizeItem ----------

function Alchemize.__clinit()
	local WndInfoItem = J.WndInfoItem
	local WndAlchemizeItem =
		Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.Alchemize$WndAlchemizeItem", WndInfoItem)
	Alchemize.WndAlchemizeItem = WndAlchemizeItem

	local GAP = 2
	local BTN_HEIGHT = 18

	function WndAlchemizeItem:init(item: any, owner: any)
		WndInfoItem.init(self, item)
		-- field initializers
		self.owner = nil

		local Messages, RedButton, PixelScene = J.Messages, J.RedButton, J.PixelScene
		local ItemSprite, ItemSpriteSheet = J.ItemSprite, J.ItemSpriteSheet
		local MissileWeapon, WndTradeItem = J.MissileWeapon, J.WndTradeItem
		local f32 = Jm.f32
		local wnd = self

		self.owner = owner

		local pos = self.height

		if canSell(item) then
			if item:quantity() == 1 or (Class.isA(item, MissileWeapon) and item:isUpgradable()) then
				if Class.isA(item, MissileWeapon) and item.extraThrownLeft then
					local warn = PixelScene.renderTextBlock(Messages.get(J.WndUpgrade, "thrown_dust"), 6)
					warn:hardlight(J.CharSprite.WARNING)
					warn:maxWidth(self.width)
					warn:setPos(0, pos + GAP)
					self:add(warn)
					pos = warn:bottom()
				end

				local btnSell = Class.make(RedButton, Messages.get(self, "sell", item:value()))
				function btnSell.onClick(_btn: any)
					WndTradeItem.sell(item)
					wnd:hide()
					wnd:consumeAlchemize()
				end
				btnSell:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
				btnSell:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
				self:add(btnSell)

				pos = btnSell:bottom()
			else
				local priceAll = item:value()
				local btnSell1 = Class.make(RedButton, Messages.get(self, "sell_1", Jm.idiv(priceAll, item:quantity())))
				function btnSell1.onClick(_btn: any)
					WndTradeItem.sellOne(item)
					wnd:hide()
					wnd:consumeAlchemize()
				end
				btnSell1:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
				btnSell1:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
				self:add(btnSell1)
				local btnSellAll = Class.make(RedButton, Messages.get(self, "sell_all", priceAll))
				function btnSellAll.onClick(_btn: any)
					WndTradeItem.sell(item)
					wnd:hide()
					wnd:consumeAlchemize()
				end
				btnSellAll:setRect(0, f32(btnSell1:bottom() + 1), self.width, BTN_HEIGHT)
				btnSellAll:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
				self:add(btnSellAll)

				pos = btnSellAll:bottom()
			end
		end

		if item:energyVal() > 0 then
			if item:quantity() == 1 then
				local btnEnergize = Class.make(RedButton, Messages.get(self, "energize", item:energyVal()))
				function btnEnergize.onClick(_btn: any)
					if Class.isA(item, J.Trinket) then
						local WndOptions = J.WndOptions
						J.GameScene.show(
							Class.makeWith(
								WndOptions,
								{
									onSelect = function(_this: any, index: number)
										if index == 0 then
											J.WndEnergizeItem.energizeAll(item)
										end
									end,
									hide = function(this: any)
										WndOptions.hide(this)
										wnd:hide()
									end,
								},
								Class.make(ItemSprite, item),
								Messages.titleCase(item:name()),
								J.Messages.get(J.WndEnergizeItem, "trinket_warn"),
								J.Messages.get(J.WndEnergizeItem, "trinket_yes"),
								J.Messages.get(J.WndEnergizeItem, "trinket_no")
							)
						)
					else
						J.WndEnergizeItem.energizeAll(item)
						wnd:hide()
						wnd:consumeAlchemize()
					end
				end
				btnEnergize:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
				btnEnergize:icon(Class.make(ItemSprite, ItemSpriteSheet.ENERGY))
				self:add(btnEnergize)

				pos = btnEnergize:bottom()
			else
				local energyAll = item:energyVal()
				local btnEnergize1 =
					Class.make(RedButton, Messages.get(self, "energize_1", Jm.idiv(energyAll, item:quantity())))
				function btnEnergize1.onClick(_btn: any)
					J.WndEnergizeItem.energizeOne(item)
					wnd:hide()
					wnd:consumeAlchemize()
				end
				btnEnergize1:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
				btnEnergize1:icon(Class.make(ItemSprite, ItemSpriteSheet.ENERGY))
				self:add(btnEnergize1)
				local btnEnergizeAll = Class.make(RedButton, Messages.get(self, "energize_all", energyAll))
				function btnEnergizeAll.onClick(_btn: any)
					J.WndEnergizeItem.energizeAll(item)
					wnd:hide()
					wnd:consumeAlchemize()
				end
				btnEnergizeAll:setRect(0, f32(btnEnergize1:bottom() + 1), self.width, BTN_HEIGHT)
				btnEnergizeAll:icon(Class.make(ItemSprite, ItemSpriteSheet.ENERGY))
				self:add(btnEnergizeAll)

				pos = btnEnergizeAll:bottom()
			end
		end

		self:resize(self.width, Jm.toInt(pos))
	end

	-- private void consumeAlchemize()
	function WndAlchemizeItem:consumeAlchemize()
		local Item, Dungeon = J.Item, J.Dungeon
		J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
		local curItem = Item.curItem
		if curItem:quantity() <= 1 then
			curItem:detachAll(Dungeon.hero.belongings.backpack)
			if self.owner ~= nil then
				self.owner:hide()
			end
		else
			curItem:detach(Dungeon.hero.belongings.backpack)
			if self.owner ~= nil then
				self.owner:hide()
			end
			J.GameScene.selectItem(Alchemize.getItemSelector())
		end
		J.Catalog.countUse(Class.of(self))
		if Class.isA(curItem, Alchemize) and J.Random.Float() < curItem.talentChance then
			local curUser = Item.curUser
			J.Talent.onScrollUsed(curUser, curUser.pos, curItem.talentFactor, Class.of(curItem))
		end
	end
end

return Alchemize
