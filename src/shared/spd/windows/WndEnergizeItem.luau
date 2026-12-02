-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndEnergizeItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous RedButtons, the anonymous WndOptions and the static anonymous
-- WndBag.ItemSelector `selector` (made by __clinit) are objects of their classes with their
-- overrides assigned. The private static energize is a local function. The log line "You
-- energized: " is typed in the original's code, as here.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local WndInfoItem = J.WndInfoItem
local WndEnergizeItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndEnergizeItem", WndInfoItem)

local GAP = 2
local BTN_HEIGHT = 18

WndEnergizeItem.selector = nil :: any

function WndEnergizeItem:init(item: any, owner: any)
	WndInfoItem.init(self, item)

	self.owner = owner

	local Messages, RedButton, ItemSprite, ItemSpriteSheet = J.Messages, J.RedButton, J.ItemSprite, J.ItemSpriteSheet
	local wnd = self

	local pos = self.height

	if item:quantity() == 1 then
		local btnEnergize = Class.make(RedButton, Messages.get(self, "energize", item:energyVal()))
		btnEnergize.onClick = function(_btn: any)
			if Class.isA(item, J.Trinket) then
				local options = Class.make(
					J.WndOptions,
					Class.make(ItemSprite, item),
					Messages.titleCase(item:name()),
					Messages.get(WndEnergizeItem, "trinket_warn"),
					Messages.get(WndEnergizeItem, "trinket_yes"),
					Messages.get(WndEnergizeItem, "trinket_no")
				)
				options.onSelect = function(_options: any, index: number)
					if index == 0 then
						WndEnergizeItem.energizeAll(item)
					end
					WndEnergizeItem.openItemSelector()
				end
				options.hide = function(o: any)
					J.WndOptions.hide(o)
					wnd:hide()
				end
				J.Game.scene():addToFront(options)
			else
				WndEnergizeItem.energizeAll(item)
				wnd:hide()
			end
		end
		btnEnergize:setRect(0, pos + GAP, self.width, BTN_HEIGHT)
		btnEnergize:icon(Class.make(ItemSprite, ItemSpriteSheet.ENERGY))
		self:add(btnEnergize)

		pos = btnEnergize:bottom()
	else
		local energyAll = item:energyVal()
		local btnEnergize1 =
			Class.make(RedButton, Messages.get(self, "energize_1", Jm.idiv(energyAll, item:quantity())))
		btnEnergize1.onClick = function(_btn: any)
			WndEnergizeItem.energizeOne(item)
			wnd:hide()
		end
		btnEnergize1:setRect(0, pos + GAP, self.width, BTN_HEIGHT)
		btnEnergize1:icon(Class.make(ItemSprite, ItemSpriteSheet.ENERGY))
		self:add(btnEnergize1)
		local btnEnergizeAll = Class.make(RedButton, Messages.get(self, "energize_all", energyAll))
		btnEnergizeAll.onClick = function(_btn: any)
			WndEnergizeItem.energizeAll(item)
			wnd:hide()
		end
		btnEnergizeAll:setRect(0, btnEnergize1:bottom() + 1, self.width, BTN_HEIGHT)
		btnEnergizeAll:icon(Class.make(ItemSprite, ItemSpriteSheet.ENERGY))
		self:add(btnEnergizeAll)

		pos = btnEnergizeAll:bottom()
	end

	self:resize(self.width, Jm.toInt(pos))
end

function WndEnergizeItem:hide()
	WndInfoItem.hide(self)

	if self.owner ~= nil then
		self.owner:hide()
		WndEnergizeItem.openItemSelector()
	end
end

local energize

function WndEnergizeItem.energizeAll(item: any)
	local Dungeon = J.Dungeon
	if item:isEquipped(Dungeon.hero) and not item:doUnequip(Dungeon.hero, false) then
		return
	end
	item:detachAll(Dungeon.hero.belongings.backpack)
	energize(item)
end

function WndEnergizeItem.energizeOne(item: any)
	if item:quantity() <= 1 then
		WndEnergizeItem.energizeAll(item)
	else
		energize(item:detach(J.Dungeon.hero.belongings.backpack))
	end
end

energize = function(item: any)
	local Dungeon, ShatteredPixelDungeon = J.Dungeon, J.ShatteredPixelDungeon
	local hero = Dungeon.hero

	if Class.isA(ShatteredPixelDungeon.scene(), J.AlchemyScene) then
		Dungeon.energy += item:energyVal()
		ShatteredPixelDungeon.scene():createEnergy()
		if not item:isIdentified() then
			ShatteredPixelDungeon.scene():showIdentify(item)
		end
	else
		--energizing items doesn't spend time
		hero:spend(-hero:cooldown())
		Class.make(J.EnergyCrystal, item:energyVal()):doPickUp(hero)
		item:identify()
		J.GLog.h("You energized: " .. item:name())
	end
end

function WndEnergizeItem.openItemSelector(): any
	local ShatteredPixelDungeon = J.ShatteredPixelDungeon
	if Class.isA(ShatteredPixelDungeon.scene(), J.GameScene) then
		return J.GameScene.selectItem(WndEnergizeItem.selector)
	else
		local window = J.WndBag.getBag(WndEnergizeItem.selector)
		ShatteredPixelDungeon.scene():addToFront(window)
		return window
	end
end

function WndEnergizeItem.__clinit()
	local selector = Class.make(J.WndBag.ItemSelector)
	function selector.textPrompt(_self: any): string
		return J.Messages.get(WndEnergizeItem, "prompt")
	end
	function selector.itemSelectable(_self: any, item: any): boolean
		return item:energyVal() > 0
	end
	function selector.onSelect(_self: any, item: any)
		if item ~= nil then
			local ShatteredPixelDungeon = J.ShatteredPixelDungeon
			local parentWnd = WndEnergizeItem.openItemSelector()
			if Class.isA(ShatteredPixelDungeon.scene(), J.GameScene) then
				J.GameScene.show(Class.make(WndEnergizeItem, item, parentWnd))
			else
				ShatteredPixelDungeon.scene():addToFront(Class.make(WndEnergizeItem, item, parentWnd))
			end
		end
	end
	WndEnergizeItem.selector = selector
end

return WndEnergizeItem
