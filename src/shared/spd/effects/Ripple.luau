-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Ripple.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Made by GameScene.ripple, so the level and the tilemap exist when it is reset.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Ripple = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Ripple", Image)

local TIME_TO_FADE = f32(0.5)

function Ripple:init()
	Image.init(self, J.Effects.get(J.Effects.Type.RIPPLE))
	self.time = 0
end

function Ripple:reset(p: number)
	self:revive()

	local width = J.Dungeon.level:width()
	local SIZE = J.DungeonTilemap.SIZE
	self.x = (p % width) * SIZE
	self.y = (p // width) * SIZE

	self.origin:set(self._width / 2, self._height / 2)
	self.scale:set(0)

	self.time = TIME_TO_FADE
end

function Ripple:update()
	Image.update(self)

	self.time = f32(self.time - J.Game.elapsed)
	if self.time <= 0 then
		self:kill()
	else
		local p = f32(self.time / TIME_TO_FADE)
		self.scale:set(1 - p)
		self:alpha(p)
	end
end

return Ripple
