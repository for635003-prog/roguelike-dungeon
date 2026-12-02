-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndBlacksmith.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- NPC.sprite() is Mob's `sprite_()` in the port. The static nested WndReforge and WndSmith are
-- fields of this module; the private inner HardenSelector and UpgradeSelector, and WndSmith's
-- private inner RewardWindow, read their window: they take it as the first argument of their
-- constructors (`outer`), as WndTabbed's tabs. The anonymous RedButtons, ItemButtons, WndOptions
-- and WndReforge's `itemSelector` (made by its field initializer) are objects of their classes with
-- their overrides assigned; the three anonymous WndOptions, which differ only in their texts and
-- onSelect, are made by the local showOptions. `(WIDTH - BTN_GAP) / 2` is a float division in
-- WndReforge (its BTN_GAP is a float) and an int one in WndSmith.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndBlacksmith = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBlacksmith", Window)

local WIDTH_P = 120
local WIDTH_L = 180

local GAP = 2

local function Quest(): any
	return J.Blacksmith.Quest
end

-- shows a WndOptions from the troll whose onSelect is `onSelect`
local function showOptions(troll: any, message: string, yes: string, no: string, onSelect: (number) -> ())
	local Messages = J.Messages
	local options = Class.make(
		J.WndOptions,
		troll:sprite_(),
		Messages.titleCase(troll:name()),
		message,
		Messages.get(WndBlacksmith, yes),
		Messages.get(WndBlacksmith, no)
	)
	function options.onSelect(_o: any, index: number)
		onSelect(index)
	end
	J.GameScene.show(options)
end

function WndBlacksmith:init(troll: any, hero: any)
	Window.init(self)

	local PixelScene, Messages, RedButton = J.PixelScene, J.Messages, J.RedButton
	local Dungeon, Notes = J.Dungeon, J.Notes
	local wnd = self

	local width = if PixelScene.landscape() then WIDTH_L else WIDTH_P

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(troll:sprite_())
	titlebar:label(Messages.titleCase(troll:name()))
	titlebar:setRect(0, 0, width, 0)
	self:add(titlebar)

	local message = PixelScene.renderTextBlock(Messages.get(self, "prompt", Quest().favor), 6)
	message:maxWidth(width)
	message:setPos(0, titlebar:bottom() + GAP)
	self:add(message)

	local buttons = Class.make(J.ArrayList)

	local pickaxeCost = if Quest().freePickaxe then 0 else 250
	local pickaxe = Class.make(RedButton, Messages.get(self, "pickaxe", pickaxeCost), 6)
	function pickaxe.onClick(_btn: any)
		showOptions(
			troll,
			Messages.get(WndBlacksmith, "pickaxe_verify")
				.. (if pickaxeCost == 0 then "\n\n" .. Messages.get(WndBlacksmith, "pickaxe_free") else ""),
			"pickaxe_yes",
			"pickaxe_no",
			function(index: number)
				if index == 0 then
					local q = Quest()
					if q.pickaxe:doPickUp(Dungeon.hero) then
						J.GLog.i(Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", q.pickaxe:name())))
					else
						Dungeon.level:drop(q.pickaxe, Dungeon.hero.pos).sprite:drop()
					end
					q.favor -= pickaxeCost
					q.pickaxe = nil
					wnd:hide()

					if not q.rewardsAvailable() then
						Notes.remove(Notes.Landmark.TROLL)
					end
				end
			end
		)
	end
	pickaxe:enable(Quest().pickaxe ~= nil and Quest().favor >= pickaxeCost)
	buttons:add(pickaxe)

	local reforgecost = 500 + 1000 * Quest().reforges
	local reforge = Class.make(RedButton, Messages.get(self, "reforge", reforgecost), 6)
	function reforge.onClick(_btn: any)
		J.GameScene.show(Class.make(WndBlacksmith.WndReforge, troll, wnd))
	end
	reforge:enable(Quest().favor >= reforgecost)
	buttons:add(reforge)

	local hardenCost = 500 + 1000 * Quest().hardens
	local harden = Class.make(RedButton, Messages.get(self, "harden", hardenCost), 6)
	function harden.onClick(_btn: any)
		J.GameScene.selectItem(Class.make(WndBlacksmith.HardenSelector, wnd))
	end
	harden:enable(Quest().favor >= hardenCost)
	buttons:add(harden)

	local upgradeCost = 1000 + 1000 * Quest().upgrades
	local upgrade = Class.make(RedButton, Messages.get(self, "upgrade", upgradeCost), 6)
	function upgrade.onClick(_btn: any)
		J.GameScene.selectItem(Class.make(WndBlacksmith.UpgradeSelector, wnd))
	end
	upgrade:enable(Quest().favor >= upgradeCost)
	buttons:add(upgrade)

	local smith = Class.make(RedButton, Messages.get(self, "smith", 2000), 6)
	function smith.onClick(_btn: any)
		showOptions(troll, Messages.get(WndBlacksmith, "smith_verify"), "smith_yes", "smith_no", function(index: number)
			if index == 0 then
				local q = Quest()
				q.favor -= 2000
				q.smiths += 1
				wnd:hide()
				J.GameScene.show(Class.make(WndBlacksmith.WndSmith, troll, hero))
			end
		end)
	end
	smith:enable(Quest().favor >= 2000)
	buttons:add(smith)

	local cashOut = Class.make(RedButton, Messages.get(self, "cashout"), 6)
	function cashOut.onClick(_btn: any)
		showOptions(
			troll,
			Messages.get(WndBlacksmith, "cashout_verify", Quest().favor),
			"cashout_yes",
			"cashout_no",
			function(index: number)
				if index == 0 then
					Class.make(J.Gold, Quest().favor):doPickUp(Dungeon.hero, Dungeon.hero.pos)
					Quest().favor = 0
					wnd:hide()
				end
			end
		)
	end
	cashOut:enable(Quest().favor > 0)
	buttons:add(cashOut)

	local pos = f32(message:bottom() + 3 * GAP)
	for _, b in buttons do
		b.leftJustify = true
		b.multiline = true
		b:setSize(width, b:reqHeight())
		b:setRect(0, pos, width, b:reqHeight())
		b:enable(b.active) --so that it's visually reflected
		self:add(b)
		pos = f32(b:bottom() + GAP)
	end

	self:resize(width, Jm.toInt(pos))
end

-- ---------------- WndReforge ----------------

local WndReforge = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBlacksmith$WndReforge", Window)
WndBlacksmith.WndReforge = WndReforge

local REFORGE_WIDTH = 120
local REFORGE_BTN_SIZE = 32
local REFORGE_GAP = 2
local REFORGE_BTN_GAP = 5

local makeReforgeSelector

function WndReforge:init(troll: any, wndParent: any)
	Window.init(self)
	-- field initializer
	self.itemSelector = makeReforgeSelector(self)

	local PixelScene, Messages, ItemButton, RedButton = J.PixelScene, J.Messages, J.ItemButton, J.RedButton
	local wnd = self

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(troll:sprite_())
	titlebar:label(Messages.titleCase(troll:name()))
	titlebar:setRect(0, 0, REFORGE_WIDTH, 0)
	self:add(titlebar)

	local message = PixelScene.renderTextBlock(Messages.get(self, "message"), 6)
	message:maxWidth(REFORGE_WIDTH)
	message:setPos(0, titlebar:bottom() + REFORGE_GAP)
	self:add(message)

	local btnItem1 = Class.make(ItemButton)
	function btnItem1.onClick(_btn: any)
		wnd.btnPressed = wnd.btnItem1
		J.GameScene.selectItem(wnd.itemSelector)
	end
	self.btnItem1 = btnItem1
	btnItem1:setRect(
		(REFORGE_WIDTH - REFORGE_BTN_GAP) / 2 - REFORGE_BTN_SIZE,
		f32(f32(message:top() + message:height()) + REFORGE_BTN_GAP),
		REFORGE_BTN_SIZE,
		REFORGE_BTN_SIZE
	)
	self:add(btnItem1)

	local btnItem2 = Class.make(ItemButton)
	function btnItem2.onClick(_btn: any)
		wnd.btnPressed = wnd.btnItem2
		J.GameScene.selectItem(wnd.itemSelector)
	end
	self.btnItem2 = btnItem2
	btnItem2:setRect(f32(btnItem1:right() + REFORGE_BTN_GAP), btnItem1:top(), REFORGE_BTN_SIZE, REFORGE_BTN_SIZE)
	self:add(btnItem2)

	local btnReforge = Class.make(RedButton, Messages.get(self, "reforge"))
	function btnReforge.onClick(_btn: any)
		local Dungeon, Notes = J.Dungeon, J.Notes
		local first, second
		if wnd.btnItem1:item():trueLevel() >= wnd.btnItem2:item():trueLevel() then
			first = wnd.btnItem1:item()
			second = wnd.btnItem2:item()
		else
			first = wnd.btnItem2:item()
			second = wnd.btnItem1:item()
		end

		J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE)
		J.ScrollOfUpgrade.upgrade_(Dungeon.hero)
		J.Item.evoke(Dungeon.hero)

		if second:isEquipped(Dungeon.hero) then
			second:doUnequip(Dungeon.hero, false)
		end
		second:detachAll(Dungeon.hero.belongings.backpack)

		if Class.isA(second, J.Armor) then
			local seal = second:checkSeal()
			if seal ~= nil then
				Dungeon.level:drop(seal, Dungeon.hero.pos)
			end
		elseif Class.isA(second, J.MissileWeapon) then
			J.Buff
				.affect(Dungeon.hero, J.MissileWeapon.UpgradedSetTracker).levelThresholds
				:put(second.setID, Jm.INT_MAX)
		end

		--preserves enchant/glyphs if present
		-- selene: allow(if_same_then_else)
		if Class.isA(first, J.Weapon) and first:hasGoodEnchant() then
			first:upgrade(true)
		elseif Class.isA(first, J.Armor) and first:hasGoodGlyph() then
			first:upgrade(true)
		else
			first:upgrade()
		end
		J.Badges.validateItemLevelAquired(first)
		J.Item.updateQuickslot()

		local q = Quest()
		q.favor -= 500 + 1000 * q.reforges
		q.reforges += 1

		if not q.rewardsAvailable() then
			Notes.remove(Notes.Landmark.TROLL)
		end

		wnd:hide()
		if wndParent ~= nil then
			wndParent:hide()
		end
	end
	self.btnReforge = btnReforge
	btnReforge:enable(false)
	btnReforge:setRect(0, f32(btnItem1:bottom() + REFORGE_BTN_GAP), REFORGE_WIDTH, 20)
	self:add(btnReforge)

	self:resize(REFORGE_WIDTH, Jm.toInt(f32(btnReforge:bottom())))
end

-- the anonymous WndBag.ItemSelector of WndReforge's field `itemSelector`
makeReforgeSelector = function(wnd: any): any
	local s = Class.make(J.WndBag.ItemSelector)
	function s.textPrompt(_s: any): string
		return J.Messages.get(WndReforge, "prompt")
	end
	function s.preferredBag(_s: any): any
		return J.Belongings.Backpack
	end
	function s.itemSelectable(_s: any, item: any): boolean
		return item:isIdentified() and not item.cursed and item:isUpgradable()
	end
	function s.onSelect(_s: any, item: any)
		if item ~= nil and wnd.btnPressed.parent ~= nil then
			wnd.btnPressed:item(item)

			local item1 = wnd.btnItem1:item()
			local item2 = wnd.btnItem2:item()

			--need 2 items
			-- selene: allow(if_same_then_else)
			if item1 == nil or item2 == nil then
				wnd.btnReforge:enable(false)

			--both of the same type
			elseif Class.of(item1) ~= Class.of(item2) then
				wnd.btnReforge:enable(false)

			--and not the literal same item
			elseif item1 == item2 then
				wnd.btnReforge:enable(false)
			else
				wnd.btnReforge:enable(true)
			end
		end
	end
	return s
end

-- ---------------- HardenSelector ----------------

local ItemSelector = J.WndBag.ItemSelector

local HardenSelector =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBlacksmith$HardenSelector", ItemSelector)
WndBlacksmith.HardenSelector = HardenSelector

function HardenSelector:init(outer: any)
	ItemSelector.init(self)
	self.outer = outer
end

function HardenSelector:textPrompt(): string
	return J.Messages.get(self, "prompt")
end

function HardenSelector:preferredBag(): any
	return J.Belongings.Backpack
end

function HardenSelector:itemSelectable(item: any): boolean
	return item:isUpgradable()
		and item:isIdentified()
		and not item.cursed
		and (
			(Class.isA(item, J.Weapon) and not item.enchantHardened)
			or (Class.isA(item, J.Armor) and not item.glyphHardened)
		)
end

function HardenSelector:onSelect(item: any)
	if item ~= nil then
		local Notes = J.Notes
		if Class.isA(item, J.Weapon) then
			item.enchantHardened = true
		elseif Class.isA(item, J.Armor) then
			item.glyphHardened = true
		end

		local q = Quest()
		q.favor -= 500 + 1000 * q.hardens
		q.hardens += 1

		self.outer:hide()

		J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE)
		J.Item.evoke(J.Dungeon.hero)

		if not q.rewardsAvailable() then
			Notes.remove(Notes.Landmark.TROLL)
		end
	end
end

-- ---------------- UpgradeSelector ----------------

local UpgradeSelector =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBlacksmith$UpgradeSelector", ItemSelector)
WndBlacksmith.UpgradeSelector = UpgradeSelector

function UpgradeSelector:init(outer: any)
	ItemSelector.init(self)
	self.outer = outer
end

function UpgradeSelector:textPrompt(): string
	return J.Messages.get(self, "prompt")
end

function UpgradeSelector:preferredBag(): any
	return J.Belongings.Backpack
end

function UpgradeSelector:itemSelectable(item: any): boolean
	return item:isUpgradable() and item:isIdentified() and not item.cursed and item:level() < 2
end

function UpgradeSelector:onSelect(item: any)
	if item ~= nil then
		local Notes = J.Notes
		item:upgrade()
		local q = Quest()
		local upgradeCost = 1000 + 1000 * q.upgrades
		q.favor -= upgradeCost
		q.upgrades += 1

		self.outer:hide()

		J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE)
		J.ScrollOfUpgrade.upgrade_(J.Dungeon.hero)
		J.Item.evoke(J.Dungeon.hero)

		J.Badges.validateItemLevelAquired(item)

		if not q.rewardsAvailable() then
			Notes.remove(Notes.Landmark.TROLL)
		end

		J.Catalog.countUse(Class.of(item))
	end
end

-- ---------------- WndSmith ----------------

local WndSmith = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBlacksmith$WndSmith", Window)
WndBlacksmith.WndSmith = WndSmith

local SMITH_WIDTH = 128
local SMITH_BTN_SIZE = 28
local SMITH_BTN_GAP = 4
local SMITH_GAP = 2

function WndSmith:init(troll: any, hero: any)
	Window.init(self)

	local PixelScene, Messages, ItemButton = J.PixelScene, J.Messages, J.ItemButton
	local wnd = self

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(troll:sprite_())
	titlebar:label(Messages.titleCase(troll:name()))

	local message = PixelScene.renderTextBlock(Messages.get(self, "prompt"), 6)

	titlebar:setRect(0, 0, SMITH_WIDTH, 0)
	self:add(titlebar)

	message:maxWidth(SMITH_WIDTH)
	message:setPos(0, titlebar:bottom() + SMITH_GAP)
	self:add(message)

	local q = Quest()
	if q.smithRewards == nil or q.smithRewards:isEmpty() then
		q.generateRewards(false)
	end

	local count = 0
	for _, i in q.smithRewards do
		count += 1
		local btnReward = Class.make(ItemButton)
		function btnReward.onClick(btn: any)
			J.GameScene.show(Class.make(WndSmith.RewardWindow, wnd, troll, hero, btn:item()))
		end
		btnReward:item(i)
		btnReward:setRect(
			count * (SMITH_WIDTH - SMITH_BTN_GAP) // q.smithRewards:size() - SMITH_BTN_SIZE,
			f32(f32(message:top() + message:height()) + SMITH_BTN_GAP),
			SMITH_BTN_SIZE,
			SMITH_BTN_SIZE
		)
		self:add(btnReward)
	end

	self:resize(SMITH_WIDTH, Jm.toInt(f32(message:bottom())) + 2 * SMITH_BTN_GAP + SMITH_BTN_SIZE)
end

function WndSmith:onBackPressed()
	--do nothing
end

-- ---------------- WndSmith.RewardWindow ----------------

local WndInfoItem = J.WndInfoItem
local RewardWindow =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBlacksmith$WndSmith$RewardWindow", WndInfoItem)
WndSmith.RewardWindow = RewardWindow

function RewardWindow:init(outer: any, _troll: any, _hero: any, item: any)
	WndInfoItem.init(self, item)
	self.outer = outer

	local Messages, RedButton = J.Messages, J.RedButton
	local rw = self

	local btnConfirm = Class.make(RedButton, Messages.get(J.WndSadGhost, "confirm"))
	function btnConfirm.onClick(_btn: any)
		local Dungeon, Notes = J.Dungeon, J.Notes
		rw:hide()

		local q = Quest()
		if Class.isA(item, J.Weapon) and q.smithEnchant ~= nil then
			item:enchant(q.smithEnchant)
		elseif Class.isA(item, J.Armor) and q.smithGlyph ~= nil then
			item:inscribe(q.smithGlyph)
		end

		item:identify(false)
		J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE)
		J.Item.evoke(Dungeon.hero)
		if item:doPickUp(Dungeon.hero) then
			J.GLog.i(Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", item:name())))
		else
			Dungeon.level:drop(item, Dungeon.hero.pos).sprite:drop()
		end
		outer:hide()
		q.smithRewards = nil

		if not q.rewardsAvailable() then
			Notes.remove(Notes.Landmark.TROLL)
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

return WndBlacksmith
