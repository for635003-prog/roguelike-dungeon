-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/BusyIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local BusyIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BusyIndicator", Image)

function BusyIndicator:init()
	Image.init(self)
	self:copy(J.Icons.BUSY:get())

	self.origin:set(self._width / 2, self._height / 2)
	self.angularSpeed = 720
end

function BusyIndicator:update()
	Image.update(self)
	local hero = J.Dungeon.hero
	self.visible = hero:isAlive() and not hero._ready
end

return BusyIndicator
