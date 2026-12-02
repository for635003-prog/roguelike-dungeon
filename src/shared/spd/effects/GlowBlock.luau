-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/GlowBlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Gizmo = J.Gizmo
local GlowBlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.GlowBlock", Gizmo)

function GlowBlock:init(target: any)
	Gizmo.init(self)
	self.target = target
end

function GlowBlock:update()
	Gizmo.update(self)
	-- wavers between 0.4f and 0.6f once per second
	self.target:tint(
		f32(1.33),
		f32(1.33),
		f32(0.83),
		f32(0.5 + f32(0.1) * f32(math.cos(math.pi * 2 * J.Game.timeTotal)))
	)
end

function GlowBlock:darken()
	self.target:resetColor()
	self:killAndErase()
end

function GlowBlock.lighten(sprite: any): any
	local glowBlock = Class.make(GlowBlock, sprite)
	if sprite.parent ~= nil then
		sprite.parent:add(glowBlock)
	end
	return glowBlock
end

return GlowBlock
