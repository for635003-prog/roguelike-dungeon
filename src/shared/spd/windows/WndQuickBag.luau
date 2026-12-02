-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndQuickBag.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each slot is an InventorySlot with onClick, onLongClick and hoverText assigned; inside them
-- `item` is the slot's item, as in the anonymous class. `GameScene.uiCamera` is PixelScene's static
-- uiCamera, which GameScene inherits.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndQuickBag = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndQuickBag", Window)

WndQuickBag.bag = nil :: any

function WndQuickBag:init(bag: any)
	local Chrome, PixelScene, Dungeon, Game = J.Chrome, J.PixelScene, J.Dungeon, J.Game
	local WndBag = J.WndBag
	Window.init(self, 0, 0, Chrome.get(Chrome.Type.TOAST_TR))

	if WndBag.INSTANCE ~= nil then
		WndBag.INSTANCE:hide()
	end
	WndBag.INSTANCE = self

	WndQuickBag.bag = bag

	local width, height = 0, 0
	local maxWidth = if PixelScene.landscape() then 240 else 135
	local left = 0
	local top = 10

	local items = Class.make(J.ArrayList)

	local Talent, Artifact = J.Talent, J.Artifact
	for _, i in (if bag == nil then Dungeon.hero.belongings else bag) do
		if i:defaultAction() == nil then
			continue
		end
		if Class.isA(i, J.Bag) then
			continue
		end
		if
			Class.isA(i, Artifact)
			and not i:isEquipped(Dungeon.hero)
			and (not Class.isA(i, J.CloakOfShadows) or not Dungeon.hero:hasTalent(Talent.LIGHT_CLOAK))
			and (not Class.isA(i, J.HolyTome) or not Dungeon.hero:hasTalent(Talent.LIGHT_READING))
		then
			continue
		end
		items:add(i)
	end

	J.Collections.sort(items, WndQuickBag.quickBagComparator)

	local btnWidth = 16
	local btnHeight = 20

	-- height of the toolbar and status pane, plus a little extra
	local targetHeight = PixelScene.uiCamera.height - 100
	local rows = Jm.toInt(math.ceil(Jm.f32(items:size() / ((maxWidth + 1) // (btnWidth + 1)))))
	local expectedHeight = rows * btnHeight + (rows - 1)
	while expectedHeight > targetHeight and btnHeight > 16 do
		btnHeight -= 1
		expectedHeight -= rows
	end

	local wnd = self
	for _, i in items do
		local slot = Class.make(J.InventorySlot, i)
		function slot.onClick(s: any)
			local item = s._item
			if Dungeon.hero == nil or not Dungeon.hero:isAlive() or not Dungeon.hero.belongings:contains(item) then
				Game.scene():addToFront(Class.make(J.WndUseItem, wnd, item))
				return
			end

			wnd:hide()
			item:execute(Dungeon.hero)
			if item.usesTargeting and bag ~= nil then
				local idx = Dungeon.quickslot:getSlot(WndQuickBag.bag)
				if idx ~= -1 then
					J.QuickSlotButton.useTargeting(idx)
					bag.quickUseItem = item
				end
			end
		end
		function slot.onLongClick(s: any): boolean
			Game.scene():addToFront(Class.make(J.WndUseItem, wnd, s._item))
			return true
		end
		function slot.hoverText(_s: any): string?
			return nil -- no tooltips here
		end
		slot:showExtraInfo(false)
		slot:setRect(left, top, btnWidth, btnHeight)
		self:add(slot)

		if width < slot:right() then
			width = slot:right()
		end
		if height < slot:bottom() then
			height = slot:bottom()
		end

		left += btnWidth + 1

		if left + btnWidth > maxWidth then
			left = 0
			top += btnHeight + 1
		end
	end

	local Messages = J.Messages
	local txtTitle = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(self, "title")), 8)
	txtTitle:hardlight(Window.TITLE_COLOR)
	if txtTitle:width() > width then
		width = txtTitle:width()
	end

	txtTitle:setPos((width - txtTitle:width()) / 2, (10 - txtTitle:height()) / 2 - 1)
	PixelScene.align(txtTitle)
	self:add(txtTitle)

	self:resize(Jm.toInt(width), Jm.toInt(height))

	local bottom = PixelScene.uiCamera.height

	-- offset to be above the toolbar
	self:offset(0, Jm.toInt(Jm.idiv(bottom, 2) - 30 - height / 2))
end

function WndQuickBag.quickBagComparator(lhs: any, rhs: any): number
	local Dungeon = J.Dungeon
	if lhs:isEquipped(Dungeon.hero) and not rhs:isEquipped(Dungeon.hero) then
		return -1
	elseif not lhs:isEquipped(Dungeon.hero) and rhs:isEquipped(Dungeon.hero) then
		return 1
	else
		local Category = J.Generator.Category
		return Category.order(lhs) - Category.order(rhs)
	end
end

function WndQuickBag:hide()
	Window.hide(self)
	local WndBag = J.WndBag
	if WndBag.INSTANCE == self then
		WndBag.INSTANCE = nil
	end
end

return WndQuickBag
