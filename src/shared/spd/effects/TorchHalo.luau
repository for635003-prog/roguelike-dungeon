-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/TorchHalo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Halo = J.Halo
local TorchHalo = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.TorchHalo", Halo)

function TorchHalo:init(sprite: any)
	Halo.init(self, 20, 0xFFDDCC, f32(0.2))
	self.phase = 0
	self.target = sprite
	self.am = 0
end

function TorchHalo:update()
	Halo.update(self)

	local elapsed = J.Game.elapsed
	if self.phase < 0 then
		self.phase = f32(self.phase + elapsed)
		if self.phase >= 0 then
			self:killAndErase()
		else
			self.scale:set(f32(f32((2 + self.phase) * self._radius) / Halo.RADIUS))
			self.am = -self.phase * self._brightness
		end
	elseif self.phase < 1 then
		self.phase = f32(self.phase + f32(2 * elapsed))
		if self.phase >= 1 then
			self.phase = 1
		end
		self.scale:set(f32(f32(self.phase * self._radius) / Halo.RADIUS))
		self.am = self.phase * self._brightness
	end

	local target = self.target
	self:point(target.x + target:width() / 2, target.y + target:height() / 2)
end

function TorchHalo:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Halo.draw(self)
	Blending.setNormalMode()
end

function TorchHalo:putOut()
	self.phase = -1
end

return TorchHalo
