-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/ShieldHalo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Halo = J.Halo
local ShieldHalo = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.ShieldHalo", Halo)

function ShieldHalo:init(sprite: any)
	-- rectangular sprite to circular radius. Pythagorean theorem
	Halo.init(self, f32(math.sqrt((sprite:width() / 2) ^ 2 + (sprite:height() / 2) ^ 2)), 0xBBAACC, 1)

	self.am = f32(-0.33)
	self.aa = f32(0.33)

	self.target = sprite

	self.phase = 1
end

function ShieldHalo:update()
	Halo.update(self)

	if self.phase < 1 then
		self.phase = f32(self.phase - J.Game.elapsed)
		if self.phase <= 0 then
			self:killAndErase()
		else
			self.scale:set(f32(f32((2 - self.phase) * self._radius) / Halo.RADIUS))
			self.am = self.phase * -1
			self.aa = self.phase * 1
		end
	end

	self.visible = self.target.visible
	if self.visible then
		local p = self.target:center()
		self:point(p.x, p.y)
	end
end

function ShieldHalo:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Halo.draw(self)
	Blending.setNormalMode()
end

function ShieldHalo:putOut()
	self.phase = f32(0.999)
end

return ShieldHalo
