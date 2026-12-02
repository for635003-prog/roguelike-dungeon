-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/EarthParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local EarthParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.EarthParticle", PixelParticle)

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

function EarthParticle.__clinit()
	EarthParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(EarthParticle):reset(x, y)
	end, false)
	EarthParticle.SMALL = factory(function(emitter, _index, x, y)
		emitter:recycle(EarthParticle):resetSmall(x, y)
	end, false)
	EarthParticle.FALLING = factory(function(emitter, _index, x, y)
		emitter:recycle(EarthParticle):resetFalling(x, y)
	end, false)
end

function EarthParticle:init()
	PixelParticle.init(self)

	self:color(J.ColorMath.random(0x444444, 0x777766))
	self.angle = J.Random.Float(-30, 30)
end

function EarthParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.lifespan = f32(0.5)
	self.left = self.lifespan
	self._size = 16
	self.acc.y = 0
	self.speed.y = 0
	self.angularSpeed = 0
end

function EarthParticle:resetSmall(x: number, y: number)
	self:reset(x, y)
	self.lifespan = 1
	self.left = self.lifespan
	self._size = 8
end

function EarthParticle:resetFalling(x: number, y: number)
	self:reset(x, y)
	self.lifespan = 1
	self.left = self.lifespan
	self._size = 8
	self.acc.y = 30
	self.speed.y = -5
	self.angularSpeed = J.Random.Float(-90, 90)
end

function EarthParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self:size((if p < 0.5 then p else 1 - p) * self._size)
end

return EarthParticle
