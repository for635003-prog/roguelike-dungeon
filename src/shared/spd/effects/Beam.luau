-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Beam.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructor is private; the four rays are its subclasses. The ray is the original's image of
-- effects.png, rotated and stretched by the presenter.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Beam = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Beam", Image)

local A = 180 / math.pi

-- new Beam(PointF s, PointF e, Effects.Type asset, float duration)
function Beam:init(s: any, e: any, asset: any, duration: number)
	Image.init(self, J.Effects.get(asset))

	self.origin:set(0, self._height / 2)

	self.x = f32(s.x - self.origin.x)
	self.y = f32(s.y - self.origin.y)

	local dx = f32(e.x - s.x)
	local dy = f32(e.y - s.y)
	self.angle = f32(math.atan2(dy, dx) * A)
	self.scale.x = f32(f32(math.sqrt(dx * dx + dy * dy)) / self._width)

	self.duration = f32(duration)
	self.timeLeft = self.duration
end

local function ray(name: string, type: string, duration: number, tint: boolean?): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Beam$" .. name, Beam)
	function cls:init(s: any, e: any)
		Beam.init(self, s, e, J.Effects.Type[type], duration)
		if tint then
			self:tint(1, 1, 0.25, 1)
		end
	end
	return cls
end

Beam.DeathRay = ray("DeathRay", "DEATH_RAY", 0.5)
Beam.LightRay = ray("LightRay", "LIGHT_RAY", 1)
Beam.SunRay = ray("SunRay", "LIGHT_RAY", 1, true)
Beam.HealthRay = ray("HealthRay", "HEALTH_RAY", 0.75)

function Beam:update()
	Image.update(self)

	local p = f32(self.timeLeft / self.duration)
	self:alpha(p)
	self.scale:set(self.scale.x, p)

	self.timeLeft = f32(self.timeLeft - J.Game.elapsed)
	if self.timeLeft <= 0 then
		self:killAndErase()
	end
end

function Beam:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Image.draw(self)
	Blending.setNormalMode()
end

return Beam
