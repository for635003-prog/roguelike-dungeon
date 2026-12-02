-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndCombo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each move's anonymous RedButton is a RedButton with onClick assigned; the anonymous Item of the
-- weapon placeholder is an Item with its image set.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndCombo = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndCombo", Window)

local WIDTH_P = 120
local WIDTH_L = 180

local MARGIN = 2

function WndCombo:init(combo: any)
	Window.init(self)

	local PixelScene, Messages, Dungeon = J.PixelScene, J.Messages, J.Dungeon

	local width = if PixelScene.landscape() then WIDTH_L else WIDTH_P

	local pos = MARGIN
	local title = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(self, "title")), 9)
	title:hardlight(Window.TITLE_COLOR)
	title:setPos(f32(width - title:width()) / 2, pos)
	title:maxWidth(width - MARGIN * 2)
	self:add(title)

	pos = f32(title:bottom() + 3 * MARGIN)

	-- made as the original makes it, and not shown
	local _icon
	if Dungeon.hero.belongings:weapon() ~= nil then
		_icon = Class.make(J.ItemSprite, Dungeon.hero.belongings:weapon()._image, nil)
	else
		local item = Class.make(J.Item)
		item._image = J.ItemSpriteSheet.WEAPON_HOLDER
		_icon = Class.make(J.ItemSprite, item)
	end

	local wnd = self
	local RedButton = J.RedButton
	for _, move in J.Combo.ComboMove.values() do
		local text = "_"
			.. Messages.titleCase(move:title())
			.. " "
			.. Messages.get(self, "combo_req", move.comboReq)
			.. ":_ "
			.. move:desc(combo:getComboCount())
		local moveBtn = Class.make(RedButton, text, 6)
		function moveBtn.onClick(btn: any)
			RedButton.onClick(btn)
			wnd:hide()
			combo:useMove(move)
		end
		moveBtn.leftJustify = true
		moveBtn.multiline = true
		moveBtn:setSize(width, moveBtn:reqHeight())
		moveBtn:setRect(0, pos, width, moveBtn:reqHeight())
		moveBtn:enable(combo:canUseMove(move))
		self:add(moveBtn)

		pos = f32(moveBtn:bottom() + MARGIN)
	end

	self:resize(width, Jm.toInt(pos))
end

return WndCombo
