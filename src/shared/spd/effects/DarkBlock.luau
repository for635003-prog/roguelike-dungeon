-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/DarkBlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Gizmo = J.Gizmo
local DarkBlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.DarkBlock", Gizmo)

function DarkBlock:init(target: any)
	Gizmo.init(self)
	self.target = target
end

function DarkBlock:update()
	Gizmo.update(self)
	self.target:brightness(J.Jm.f32(0.4))
end

function DarkBlock:lighten()
	self.target:resetColor()
	self:killAndErase()
end

function DarkBlock.darken(sprite: any): any
	local darkBlock = Class.make(DarkBlock, sprite)
	if sprite.parent ~= nil then
		sprite.parent:add(darkBlock)
	end
	return darkBlock
end

return DarkBlock
