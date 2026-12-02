-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndTradeItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `WndTradeItem(Item, WndBag)` (selling) and `WndTradeItem(Heap)` (buying) are one init, told
-- apart by the first argument's class. The static `sell(Item)` and `sell(Item, Shopkeeper)`, and
-- `sellOne`'s two forms, are one function each: no shopkeeper is the one-argument form.
-- Shopkeeper is called directly (ported, #110). The anonymous RedButtons
-- and the anonymous WndOptions are objects of their classes with their overrides assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndInfoItem = J.WndInfoItem
local WndTradeItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTradeItem", WndInfoItem)

local GAP = 2
local BTN_HEIGHT = 18

local initSelling, initBuying

function WndTradeItem:init(a: any, owner: any?)
	if Class.isA(a, J.Heap) then
		initBuying(self, a)
	else
		initSelling(self, a, owner)
	end
end

--selling
initSelling = function(self: any, item: any, owner: any?)
	WndInfoItem.init(self, item)
	-- field initializers
	self.owner = nil
	self.selling = false

	local PixelScene, Messages, RedButton = J.PixelScene, J.Messages, J.RedButton
	local ItemSprite, ItemSpriteSheet = J.ItemSprite, J.ItemSpriteSheet
	local MissileWeapon = J.MissileWeapon
	local wnd = self

	self.selling = true

	self.owner = owner

	local pos = self.height

	--find the shopkeeper in the current level
	local Shopkeeper = J.Shopkeeper
	local shop = nil
	for _, ch in J.Actor.chars() do
		if Class.isA(ch, Shopkeeper) then
			shop = ch
			break
		end
	end
	local finalShop = shop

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
			WndTradeItem.sell(item, finalShop)
			wnd:hide()
		end
		btnSell:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
		btnSell:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
		self:add(btnSell)

		pos = btnSell:bottom()
	else
		local priceAll = item:value()
		local btnSell1 = Class.make(RedButton, Messages.get(self, "sell_1", Jm.idiv(priceAll, item:quantity())))
		function btnSell1.onClick(_btn: any)
			WndTradeItem.sellOne(item, finalShop)
			wnd:hide()
		end
		btnSell1:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
		btnSell1:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
		self:add(btnSell1)
		local btnSellAll = Class.make(RedButton, Messages.get(self, "sell_all", priceAll))
		function btnSellAll.onClick(_btn: any)
			WndTradeItem.sell(item, finalShop)
			wnd:hide()
		end
		btnSellAll:setRect(0, f32(btnSell1:bottom() + 1), self.width, BTN_HEIGHT)
		btnSellAll:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
		self:add(btnSellAll)

		pos = btnSellAll:bottom()
	end

	self:resize(self.width, Jm.toInt(pos))
end

--buying
initBuying = function(self: any, heap: any)
	WndInfoItem.init(self, heap)
	-- field initializers
	self.owner = nil
	self.selling = false

	local Messages, RedButton, Dungeon = J.Messages, J.RedButton, J.Dungeon
	local ItemSprite, ItemSpriteSheet = J.ItemSprite, J.ItemSpriteSheet
	local MasterThievesArmband = J.MasterThievesArmband
	local wnd = self

	self.selling = false

	J.CurrencyIndicator.showGold = true

	local item = heap:peek()

	local pos = self.height

	local price = J.Shopkeeper.sellPrice(item)

	local btnBuy = Class.make(RedButton, Messages.get(self, "buy", price))
	function btnBuy.onClick(_btn: any)
		wnd:hide()
		wnd:buy(heap)
	end
	btnBuy:setRect(0, f32(pos + GAP), self.width, BTN_HEIGHT)
	btnBuy:icon(Class.make(ItemSprite, ItemSpriteSheet.GOLD))
	btnBuy:enable(price <= Dungeon.gold)
	self:add(btnBuy)

	pos = btnBuy:bottom()

	local thievery = Dungeon.hero:buff(MasterThievesArmband.Thievery)
	if thievery ~= nil and not thievery:isCursed() and thievery:chargesToUse(item) > 0 then
		local chance = thievery:stealChance(item)
		local chargesToUse = thievery:chargesToUse(item)
		local btnSteal = Class.make(
			RedButton,
			Messages.get(self, "steal", math.min(100, Jm.toInt(f32(chance * 100))), chargesToUse),
			6
		)
		function btnSteal.onClick(_btn: any)
			if chance >= 1 then
				thievery:steal(item)
				local hero = Dungeon.hero
				local picked = heap:pickUp()
				wnd:hide()

				if not picked:doPickUp(hero) then
					Dungeon.level:drop(picked, heap.pos).sprite:drop()
				end
			else
				local options = Class.make(
					J.WndOptions,
					Class.make(ItemSprite, ItemSpriteSheet.ARTIFACT_ARMBAND),
					Messages.titleCase(Messages.get(MasterThievesArmband, "name")),
					Messages.get(WndTradeItem, "steal_warn"),
					Messages.get(WndTradeItem, "steal_warn_yes"),
					Messages.get(WndTradeItem, "steal_warn_no")
				)
				function options.onSelect(o: any, index: number)
					J.WndOptions.onSelect(o, index)
					if index == 0 then
						if thievery:steal(item) then
							local hero = Dungeon.hero
							local picked = heap:pickUp()
							wnd:hide()

							if not picked:doPickUp(hero) then
								Dungeon.level:drop(picked, heap.pos).sprite:drop()
							end
						else
							local Shopkeeper = J.Shopkeeper
							for _, mob in Dungeon.level.mobs do
								if Class.isA(mob, Shopkeeper) then
									mob:yell(Messages.get(mob, "thief"))
									mob:flee()
									break
								end
							end
							wnd:hide()
						end
					end
				end
				J.GameScene.show(options)
			end
		end
		btnSteal:setRect(0, f32(pos + 1), self.width, BTN_HEIGHT)
		btnSteal:icon(Class.make(ItemSprite, ItemSpriteSheet.ARTIFACT_ARMBAND))
		self:add(btnSteal)

		pos = btnSteal:bottom()
	end

	self:resize(self.width, Jm.toInt(pos))
end

function WndTradeItem:hide()
	WndInfoItem.hide(self)
	J.CurrencyIndicator.showGold = false

	if self.owner ~= nil then
		self.owner:hide()
	end
	if self.selling then
		J.Shopkeeper.sell()
	end
end

-- sell(Item) and sell(Item, Shopkeeper)
function WndTradeItem.sell(item: any, shop: any?)
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero

	if item:isEquipped(hero) and not item:doUnequip(hero, false) then
		return
	end
	item:detachAll(hero.belongings.backpack)

	if Class.isA(item, J.MissileWeapon) and item:isUpgradable() then
		J.Buff.affect(hero, J.MissileWeapon.UpgradedSetTracker).levelThresholds:put(item.setID, Jm.INT_MAX)
	end

	--selling items in the sell interface doesn't spend time
	hero:spend(-hero:cooldown())

	Class.make(J.Gold, item:value()):doPickUp(hero)

	if shop ~= nil then
		shop.buybackItems:add(item)
		while shop.buybackItems:size() > J.Shopkeeper.MAX_BUYBACK_HISTORY do
			shop.buybackItems:removeAt(0)
		end
	end
end

-- sellOne(Item) and sellOne(Item, Shopkeeper)
function WndTradeItem.sellOne(item: any, shop: any?)
	if item:quantity() <= 1 then
		WndTradeItem.sell(item, shop)
	else
		local hero = J.Dungeon.hero

		item = item:detach(hero.belongings.backpack)

		--selling items in the sell interface doesn't spend time
		hero:spend(-hero:cooldown())

		Class.make(J.Gold, item:value()):doPickUp(hero)

		if shop ~= nil then
			shop.buybackItems:add(item)
			while shop.buybackItems:size() > J.Shopkeeper.MAX_BUYBACK_HISTORY do
				shop.buybackItems:removeAt(0)
			end
		end
	end
end

function WndTradeItem:buy(heap: any)
	local Dungeon = J.Dungeon
	local item = heap:pickUp()
	if item == nil then
		return
	end

	local price = J.Shopkeeper.sellPrice(item)
	Dungeon.gold -= price
	J.Catalog.countUses(J.Gold, price)

	if not item:doPickUp(Dungeon.hero) then
		Dungeon.level:drop(item, heap.pos).sprite:drop()
	end
end

return WndTradeItem
