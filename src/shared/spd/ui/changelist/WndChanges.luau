-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/changelist/WndChanges.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous PointerArea that closes the window is a PointerArea with its onClick assigned.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local WndTitledMessage = J.WndTitledMessage
local WndChanges = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.changelist.WndChanges", WndTitledMessage)

function WndChanges:init(icon: any, title: string, message: string)
	WndTitledMessage.init(self, icon, title, message)

	local uiCamera = J.PixelScene.uiCamera
	local wnd = self
	local blocker = Class.make(J.PointerArea, 0, 0, uiCamera.width, uiCamera.height)
	blocker.onClick = function(_self: any, _event: any)
		wnd:onBackPressed()
	end
	blocker._camera = uiCamera
	self:add(blocker)
end

return WndChanges
