-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ExitButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local IconButton = J.IconButton
local ExitButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ExitButton", IconButton)

function ExitButton:init()
	IconButton.init(self, J.Icons.EXIT:get())

	self._width = if J.PixelScene.landscape() and not J.DeviceCompat.isDesktop() then 40 else 20
	self._height = 20
end

function ExitButton:onClick()
	local Game = J.Game
	if Class.isA(Game.scene(), J.TitleScene) then
		Game.instance:finish()
	else
		J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
	end
end

function ExitButton:keyAction(): any
	return J.GameAction.BACK
end

function ExitButton:hoverText(): string?
	local Messages = J.Messages
	return Messages.titleCase(Messages.get(J.WndKeyBindings, "back"))
end

return ExitButton
