-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/SmokeParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local SmokeParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.SmokeParticle", PixelParticle)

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

function SmokeParticle.__clinit()
	SmokeParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(SmokeParticle):reset(x, y)
	end, false)
	SmokeParticle.SPEW = factory(function(emitter, _index, x, y)
		emitter:recycle(SmokeParticle):resetSpew(x, y)
	end, false)
end

function SmokeParticle:init()
	PixelParticle.init(self)

	self:color(0x222222)

	self.acc:set(0, -40)
end

function SmokeParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.lifespan = J.Random.Float(f32(0.6), 1)
	self.left = self.lifespan
	self.speed:set(J.Random.Float(-4, 4), J.Random.Float(-8, 8))
end

function SmokeParticle:resetSpew(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.acc:set(-40, 40)

	self.lifespan = J.Random.Float(f32(0.6), 1)
	self.left = self.lifespan
	local PI = J.PointF.PI
	self.speed:polar(J.Random.Float(f32(PI * f32(1.7)), f32(PI * f32(1.8))), J.Random.Float(30, 60))
end

function SmokeParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = if p > f32(0.8) then 2 - 2 * p else p * 0.5
	self:size(16 - p * 8)
end

return SmokeParticle
