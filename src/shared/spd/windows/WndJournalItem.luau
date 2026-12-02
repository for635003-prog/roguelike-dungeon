-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndJournalItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous blocker is a PointerArea with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local WndTitledMessage = J.WndTitledMessage
local WndJournalItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndJournalItem", WndTitledMessage)

function WndJournalItem:init(icon: any, title: string, message: string)
	WndTitledMessage.init(self, icon, title, message)

	local PixelScene = J.PixelScene
	local wnd = self
	local blocker = Class.make(J.PointerArea, 0, 0, PixelScene.uiCamera.width, PixelScene.uiCamera.height)
	function blocker.onClick(_area: any, _event: any)
		wnd:onBackPressed()
	end
	blocker._camera = PixelScene.uiCamera
	self:add(blocker)
end

return WndJournalItem
