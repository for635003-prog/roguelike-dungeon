-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/particles/PixelParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `size` shares its name with PseudoPixel's method size(), so it is `_size`
-- (docs/PORTING.md section 9). Times are Java floats (f32).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PseudoPixel = J.PseudoPixel
local PixelParticle = Class.new("com.watabou.noosa.particles.PixelParticle", PseudoPixel)

function PixelParticle:init()
	PseudoPixel.init(self)

	self._size = 0

	self.lifespan = 0
	self.left = 0

	self.origin:set(0.5)
end

function PixelParticle:reset(x: number, y: number, color: number, size: number, lifespan: number)
	self:revive()

	self.x = f32(x)
	self.y = f32(y)

	self:color(color)
	self._size = f32(size)
	self:size(self._size)

	self.lifespan = f32(lifespan)
	self.left = self.lifespan
end

function PixelParticle:update()
	PseudoPixel.update(self)

	self.left = f32(self.left - f32(J.Game.elapsed))
	if self.left <= 0 then
		self:kill()
	end
end

-- ---------- PixelParticle.Shrinking ----------

local Shrinking = Class.new("com.watabou.noosa.particles.PixelParticle$Shrinking", PixelParticle)
PixelParticle.Shrinking = Shrinking

function Shrinking:update()
	PixelParticle.update(self)
	self:size(f32(f32(self._size * self.left) / self.lifespan))
end

return PixelParticle
