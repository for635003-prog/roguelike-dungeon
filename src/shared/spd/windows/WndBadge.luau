-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndBadge.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- BadgeBanner is the HUD package's: a badge window needs it, as the original's does. The anonymous
-- blocker is a PointerArea with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndBadge = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndBadge", Window)

local MAX_WIDTH = 125
local MARGIN = 4

function WndBadge:init(badge: any, unlocked: boolean)
	Window.init(self)

	local PixelScene, RenderedTextBlock, BadgeBanner = J.PixelScene, J.RenderedTextBlock, J.BadgeBanner

	local icon = BadgeBanner.image(badge.image)
	icon.scale:set(2)
	if not unlocked then
		icon:brightness(0.4)
	end
	self:add(icon)

	local title = PixelScene.renderTextBlock(badge:title(), 9)
	title:maxWidth(MAX_WIDTH - MARGIN * 2)
	title:align(RenderedTextBlock.CENTER_ALIGN)
	title:hardlight(Window.TITLE_COLOR)
	if not unlocked then
		title:hardlight(0x888822)
	end
	self:add(title)

	local desc = badge:desc()
	local unlock = J.Badges.showCompletionProgress(badge)
	if unlock ~= nil then
		desc ..= unlock
	end

	local info = PixelScene.renderTextBlock(desc, 6)
	info:maxWidth(MAX_WIDTH - MARGIN * 2)
	info:align(RenderedTextBlock.CENTER_ALIGN)
	if not unlocked then
		info:hardlight(0x888888)
		info:setHightlighting(true, 0x888822)
	end
	self:add(info)

	local w = f32(math.max(icon:width(), math.max(title:width(), info:width())) + MARGIN * 2)

	icon.x = f32(w - icon:width()) / 2
	icon.y = MARGIN
	PixelScene.align(icon)

	title:setPos(f32(w - title:width()) / 2, f32(icon.y + icon:height() + MARGIN))
	PixelScene.align(title)

	info:setPos(f32(w - info:width()) / 2, f32(title:bottom() + MARGIN))
	PixelScene.align(info)
	self:resize(Jm.toInt(w), Jm.toInt(f32(info:bottom() + MARGIN)))

	if unlocked then
		BadgeBanner.highlight(icon, badge.image)
	end

	local wnd = self
	local blocker = Class.make(J.PointerArea, 0, 0, PixelScene.uiCamera.width, PixelScene.uiCamera.height)
	function blocker.onClick(_area: any, _event: any)
		wnd:onBackPressed()
	end
	blocker._camera = PixelScene.uiCamera
	self:add(blocker)
end

return WndBadge
