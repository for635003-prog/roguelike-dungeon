-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/TrinketCatalyst.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested window WndTrinket (with its private RewardWindow, which holds its window as `outer`)
-- is made on first use (TrinketCatalyst.wndTrinket()), as it loads the interface. The four
-- trinkets it shows are rolled when it is made, as the original's are.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Item = J.Item
local TrinketCatalyst = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst", Item)

function TrinketCatalyst:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.TRINKET_CATA or 0

	self.unique = true

	self.rolledTrinkets = Class.make(J.ArrayList)
end

function TrinketCatalyst:isIdentified(): boolean
	return true
end

function TrinketCatalyst:isUpgradable(): boolean
	return false
end

function TrinketCatalyst:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if Item.doPickUp(self, hero, pos) then
		local Document = J.Document
		if not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_ALCHEMY) then
			J.GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_ALCHEMY)
		end
		return true
	else
		return false
	end
end

function TrinketCatalyst:hasRolledTrinkets(): boolean
	return not self.rolledTrinkets:isEmpty()
end

local ROLLED_TRINKETS = "rolled_trinkets"

function TrinketCatalyst:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	if not self.rolledTrinkets:isEmpty() then
		bundle:put(ROLLED_TRINKETS, self.rolledTrinkets)
	end
end

function TrinketCatalyst:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.rolledTrinkets:clear()
	if bundle:contains(ROLLED_TRINKETS) then
		self.rolledTrinkets:addAll(bundle:getCollection(ROLLED_TRINKETS))
	end
end

-- ---------- Recipe ----------

local Recipe = J.Recipe
local CataRecipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst$Recipe", Recipe)
TrinketCatalyst.Recipe = CataRecipe

function CataRecipe:testIngredients(ingredients: any): boolean
	return ingredients:size() == 1 and Class.isA(ingredients:get(0), TrinketCatalyst)
end

function CataRecipe:cost(_ingredients: any): number
	return 6
end

function CataRecipe:brew(ingredients: any): any
	--we silently re-add the catalyst so that we can clear it when a trinket is selected
	--this way player isn't totally screwed if they quit the game while selecting
	local newCata = ingredients:get(0):duplicate()
	newCata:collect()

	ingredients:get(0):quantity(0)

	J.ShatteredPixelDungeon.scene():addToFront(Class.make(TrinketCatalyst.wndTrinket(), newCata))
	local ok, err = pcall(function()
		J.Dungeon.saveAll() --do a save here as pausing alch scene doesn't otherwise save
	end)
	if not ok then
		if J.Jm.catches(err, "IOException") then
			error("RuntimeException: " .. tostring(err), 0)
		end
		error(err, 0)
	end
	return nil
end

function CataRecipe:sampleOutput(_ingredients: any): any
	return Class.make(J.Trinket.PlaceHolder)
end

-- ---------- RandomTrinket ----------

local RandomTrinket =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst$RandomTrinket", Item)
TrinketCatalyst.RandomTrinket = RandomTrinket

function RandomTrinket:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.SOMETHING or 0
end

-- ---------- WndTrinket ----------

local WndTrinket: any = nil

-- public static class WndTrinket extends Window, made on first use (it loads the interface)
function TrinketCatalyst.wndTrinket(): any
	if WndTrinket ~= nil then
		return WndTrinket
	end
	local Window, WndInfoItem = J.Window, J.WndInfoItem
	WndTrinket = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst$WndTrinket", Window)
	TrinketCatalyst.WndTrinket = WndTrinket

	local WIDTH = 120
	local BTN_SIZE = 24
	local BTN_GAP = 4
	local GAP = 2

	local NUM_TRINKETS = 4

	-- private class RewardWindow extends WndInfoItem: it holds its window as `outer` (Java's
	-- WndTrinket.this)
	local RewardWindow = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrinketCatalyst$WndTrinket$RewardWindow",
		WndInfoItem
	)
	WndTrinket.RewardWindow = RewardWindow

	function WndTrinket:init(cata: any)
		Window.init(self)
		local Messages, PixelScene, Generator = J.Messages, J.PixelScene, J.Generator
		local wnd = self

		local titlebar = Class.make(J.IconTitle)
		titlebar:icon(Class.make(J.ItemSprite, cata))
		titlebar:label(Messages.titleCase(Messages.get(TrinketCatalyst, "window_title")))
		titlebar:setRect(0, 0, WIDTH, 0)
		self:add(titlebar)

		local message = PixelScene.renderTextBlock(Messages.get(TrinketCatalyst, "window_text"), 6)
		message:maxWidth(WIDTH)
		message:setPos(0, f32(titlebar:bottom() + GAP))
		self:add(message)

		--roll new trinkets if trinkets were not already rolled
		while cata.rolledTrinkets:size() < NUM_TRINKETS do
			cata.rolledTrinkets:add(Generator.random(Generator.Category.TRINKET))
		end

		for i = 0, NUM_TRINKETS - 1 do
			local btnReward = Class.make(J.ItemButton)
			function btnReward.onClick(btn: any)
				J.ShatteredPixelDungeon.scene():addToFront(Class.make(RewardWindow, wnd, btn:item()))
			end
			btnReward:item(cata.rolledTrinkets:get(i))
			btnReward:setRect(
				(i + 1) * (WIDTH - BTN_GAP) // NUM_TRINKETS - BTN_SIZE,
				f32(f32(message:top() + message:height()) + BTN_GAP),
				BTN_SIZE,
				BTN_SIZE
			)
			self:add(btnReward)
		end

		self:resize(WIDTH, Jm.toInt(f32(f32(message:top() + message:height()) + 2 * BTN_GAP + BTN_SIZE)))
	end

	function WndTrinket:onBackPressed()
		--do nothing
	end

	function RewardWindow:init(outer: any, item: any)
		WndInfoItem.init(self, item)
		self.outer = outer

		local Messages, RedButton = J.Messages, J.RedButton
		local rw = self

		local btnConfirm = Class.make(RedButton, Messages.get(J.WndSadGhost, "confirm"))
		function btnConfirm.onClick(_btn: any)
			rw:hide()
			outer:hide()

			local Dungeon, Generator = J.Dungeon, J.Generator
			local result = item
			if Class.isA(result, RandomTrinket) then
				result = Generator.random(Generator.Category.TRINKET)
			end

			local cata = Dungeon.hero.belongings:getItem(TrinketCatalyst)

			if cata ~= nil then
				cata:detach(Dungeon.hero.belongings.backpack)
				J.Catalog.countUse(Class.of(cata))
				result:identify()
				local scene = J.ShatteredPixelDungeon.scene()
				if Class.isA(scene, J.AlchemyScene) then
					scene:craftItem(nil, result)
				else
					J.Sample.INSTANCE:play(J.Assets.Sounds.PUFF)

					if result:doPickUp(Dungeon.hero) then
						J.GLog.p(Messages.capitalize(Messages.get(J.Hero, "you_now_have", item:name())))
					else
						Dungeon.level:drop(result, Dungeon.hero.pos)
					end

					J.Statistics.itemsCrafted += 1
					J.Badges.validateItemsCrafted()

					local ok, err = pcall(Dungeon.saveAll)
					if not ok then
						if Jm.catches(err, "IOException") then
							J.ShatteredPixelDungeon.reportException(err)
						else
							error(err, 0)
						end
					end
				end
			end
		end
		btnConfirm:setRect(0, self.height + 2, self.width // 2 - 1, 16)
		self:add(btnConfirm)

		local btnCancel = Class.make(RedButton, Messages.get(J.WndSadGhost, "cancel"))
		function btnCancel.onClick(_btn: any)
			rw:hide()
		end
		btnCancel:setRect(f32(btnConfirm:right() + 2), self.height + 2, btnConfirm:width(), 16)
		self:add(btnCancel)

		self:resize(self.width, Jm.toInt(f32(btnCancel:bottom())))
	end

	return WndTrinket
end

return TrinketCatalyst
