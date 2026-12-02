-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfIntuition.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested buff IntuitionUseTracker is StoneOfIntuition.IntuitionUseTracker. The inner window
-- WndGuess is made on first use (StoneOfIntuition.wndGuess()), its constructor taking the stone
-- first; the private static curGuess is a local of this module. Potion.getUnknown,
-- Scroll.getUnknown and Ring.getUnknown are HashSets of classes: the guess buttons come in their
-- insertion order, where the original's come in identity-hash order (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local InventoryStone = J.InventoryStone
local StoneOfIntuition =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition", InventoryStone)

function StoneOfIntuition:init()
	InventoryStone.init(self)
	self._image = J.ItemSpriteSheet.STONE_INTUITION or 0
end

function StoneOfIntuition:usableOnItem(item: any): boolean
	if Class.isA(item, J.Ring) then
		return not item:isKnown()
	elseif Class.isA(item, J.Potion) then
		return not item:isKnown()
	elseif Class.isA(item, J.Scroll) then
		return not item:isKnown()
	end
	return false
end

function StoneOfIntuition:onItemSelected(item: any)
	J.GameScene.show(Class.make(StoneOfIntuition.wndGuess(), self, item))
end

function StoneOfIntuition:desc(): string
	local text = InventoryStone.desc(self)
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil then
		if Dungeon.hero:buff(StoneOfIntuition.IntuitionUseTracker) == nil then
			text ..= "\n\n" .. J.Messages.get(self, "break_info")
		else
			text ..= "\n\n" .. J.Messages.get(self, "break_warn")
		end
	end
	return text
end

-- ---------- IntuitionUseTracker ----------

local Buff = J.Buff
local IntuitionUseTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition$IntuitionUseTracker", Buff)
StoneOfIntuition.IntuitionUseTracker = IntuitionUseTracker

function IntuitionUseTracker:init()
	Buff.init(self)
	self.revivePersists = true
end

local curGuess: any = nil

-- ---------- WndGuess ----------

local WndGuess: any = nil

-- public class WndGuess extends Window, a non-static inner class: made on first use (it loads the
-- interface), its constructor taking the stone first (Java's StoneOfIntuition.this). The guess
-- button and the class buttons are RedButton and IconButtons with onClick assigned.
function StoneOfIntuition.wndGuess(): any
	if WndGuess ~= nil then
		return WndGuess
	end
	local Window = J.Window
	WndGuess = Class.inner(
		Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfIntuition$WndGuess", Window)
	)
	StoneOfIntuition.WndGuess = WndGuess

	local WIDTH = 120
	local BTN_SIZE = 20

	function WndGuess:init(stone: any, item: any)
		Window.init(self)
		local Messages, PixelScene, GLog, Item = J.Messages, J.PixelScene, J.GLog, J.Item
		local Ring, Potion, Scroll = J.Ring, J.Potion, J.Scroll
		local wnd = self

		local titlebar = Class.make(J.IconTitle)
		titlebar:icon(Class.make(J.ItemSprite, item))
		titlebar:label(Messages.titleCase(item:name()))
		titlebar:setRect(0, 0, WIDTH, 0)
		self:add(titlebar)

		local text = PixelScene.renderTextBlock(6)
		text:text(Messages.get(self, "text"))
		text:setPos(0, f32(titlebar:bottom() + 2))
		text:maxWidth(WIDTH)
		self:add(text)

		local guess = Class.make(J.RedButton, "")
		function guess.onClick(b: any)
			J.RedButton.onClick(b)
			stone:useAnimation()
			local curUser = Item.curUser
			if Class.of(item) == curGuess then
				if Class.isA(item, Ring) then
					item:setKnown()
					Item.updateQuickslot()
				else
					item:identify()
				end
				GLog.p(Messages.get(WndGuess, "correct"))
				curUser.sprite.parent:add(Class.make(J.Identification, curUser.sprite:center():offset(0, -16)))
			else
				GLog.w(Messages.get(WndGuess, "incorrect"))
			end
			if not stone.anonymous then
				J.Catalog.countUse(StoneOfIntuition)
				if curUser:buff(IntuitionUseTracker) == nil then
					J.Buff.affect(curUser, IntuitionUseTracker)
				else
					Item.curItem:detach(curUser.belongings.backpack)
					curUser:buff(IntuitionUseTracker):detach()
				end
				J.Talent.onRunestoneUsed(curUser, curUser.pos, StoneOfIntuition)
			end
			curGuess = nil
			wnd:hide()
		end
		guess.visible = false
		guess:icon(Class.make(J.ItemSprite, item))
		guess:enable(false)
		guess:setRect(0, 80, WIDTH, 20)
		self:add(guess)

		local left
		local top = f32(text:bottom() + 5)
		local rows
		local placed = 0

		local unIDed = Class.make(J.ArrayList)
		-- selene: allow(if_same_then_else)
		if item:isIdentified() then
			self:hide()
			return
		elseif Class.isA(item, Potion) then
			if Class.isA(item, J.ExoticPotion) then
				for _, i in Potion.getUnknown() do
					unIDed:add(J.ExoticPotion.regToExo:get(i))
				end
			else
				unIDed:addAll(Potion.getUnknown())
			end
		elseif Class.isA(item, Scroll) then
			if Class.isA(item, J.ExoticScroll) then
				for _, i in Scroll.getUnknown() do
					unIDed:add(J.ExoticScroll.regToExo:get(i))
				end
			else
				unIDed:addAll(Scroll.getUnknown())
			end
		elseif Class.isA(item, Ring) then
			unIDed:addAll(Ring.getUnknown())
		else
			self:hide()
			return
		end

		if unIDed:size() <= 5 then
			rows = 1
			top = f32(top + BTN_SIZE / 2)
			left = f32((WIDTH - BTN_SIZE * unIDed:size()) / 2)
		else
			rows = 2
			left = f32((WIDTH - BTN_SIZE * ((unIDed:size() + 1) // 2)) / 2)
		end

		for _, i in unIDed do
			local btn = Class.make(J.IconButton)
			function btn.onClick(b: any)
				curGuess = i
				guess.visible = true
				guess:text(Messages.titleCase(Messages.get(curGuess, "name")))
				guess:enable(true)
				J.IconButton.onClick(b)
			end
			local im = Class.make(J.Image, J.Assets.Sprites.ITEM_ICONS)
			im:frame(J.ItemSpriteSheet.Icons.film:get(J.Reflection.newInstance(i).icon))
			im.scale:set(2)
			btn:icon(im)
			btn:setRect(f32(left + placed * BTN_SIZE), top, BTN_SIZE, BTN_SIZE)
			self:add(btn)

			placed += 1
			if rows == 2 and placed == (unIDed:size() + 1) // 2 then
				placed = 0
				if unIDed:size() % 2 == 1 then
					left = f32(left + BTN_SIZE / 2)
				end
				top = f32(top + BTN_SIZE)
			end
		end

		self:resize(WIDTH, 100)
	end

	return WndGuess
end

return StoneOfIntuition
