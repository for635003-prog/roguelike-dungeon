-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/IceBlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Gizmo = J.Gizmo
local IceBlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.IceBlock", Gizmo)

function IceBlock:init(target: any)
	Gizmo.init(self)
	self.target = target
	self.phase = 0
end

function IceBlock:update()
	Gizmo.update(self)
	self.phase = f32(self.phase + f32(J.Game.elapsed * 2))
	if self.phase < 1 then
		self.target:tint(f32(0.83), f32(1.17), f32(1.33), f32(self.phase * f32(0.6)))
	else
		self.target:tint(f32(0.83), f32(1.17), f32(1.33), f32(0.6))
	end
end

function IceBlock:melt()
	self.target:resetColor()
	self:killAndErase()

	if self.visible then
		J.Splash.at(self.target:center(), 0xFFB2D6FF, 5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end
end

function IceBlock.freeze(sprite: any): any
	local iceBlock = Class.make(IceBlock, sprite)
	if sprite.parent ~= nil then
		sprite.parent:add(iceBlock)
	end
	return iceBlock
end

return IceBlock
