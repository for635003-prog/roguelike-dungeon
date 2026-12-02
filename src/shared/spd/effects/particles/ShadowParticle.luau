-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/ShadowParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Shrinking = J.PixelParticle.Shrinking
local ShadowParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.ShadowParticle", Shrinking)

-- an anonymous Emitter.Factory: an instance with emit and lightMode set (docs/PORTING.md section 3)
local function factory(emit: (any, number, number, number) -> (), light: boolean): any
	local f = Class.make(J.Emitter.Factory)
	f.emit = function(_self: any, emitter: any, index: number, x: number, y: number)
		emit(emitter, index, x, y)
	end
	f.lightMode = function(): boolean
		return light
	end
	return f
end

function ShadowParticle.__clinit()
	ShadowParticle.MISSILE = factory(function(emitter, _index, x, y)
		emitter:recycle(ShadowParticle):reset(x, y)
	end, false)
	ShadowParticle.CURSE = factory(function(emitter, _index, x, y)
		emitter:recycle(ShadowParticle):resetCurse(x, y)
	end, false)
	ShadowParticle.UP = factory(function(emitter, _index, x, y)
		emitter:recycle(ShadowParticle):resetUp(x, y)
	end, false)
end

function ShadowParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.speed:set(J.Random.Float(-5, 5), J.Random.Float(-5, 5))

	self._size = 6
	self.lifespan = f32(0.5)
	self.left = self.lifespan
end

function ShadowParticle:resetCurse(x: number, y: number)
	self:revive()

	self._size = 8
	self.lifespan = f32(0.5)
	self.left = self.lifespan

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(16, 32))
	self.x = f32(x - self.speed.x * self.lifespan)
	self.y = f32(y - self.speed.y * self.lifespan)
end

function ShadowParticle:resetUp(x: number, y: number)
	self:revive()

	self.speed:set(J.Random.Float(-8, 8), J.Random.Float(-32, -48))
	self.x = x
	self.y = y

	self._size = 6
	self.lifespan = 1
	self.left = self.lifespan
end

function ShadowParticle:update()
	Shrinking.update(self)

	local p = f32(self.left / self.lifespan)
	-- alpha: 0 -> 1 -> 0; size: 6 -> 0; color: 0x660044 -> 0x000000
	self:color(J.ColorMath.interpolate(0x000000, 0x440044, p))
	self.am = if p < 0.5 then p * p * 4 else (1 - p) * 2
end

return ShadowParticle
