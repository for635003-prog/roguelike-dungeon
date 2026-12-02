-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/BloodParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Shrinking = J.PixelParticle.Shrinking
local BloodParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.BloodParticle", Shrinking)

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

function BloodParticle.__clinit()
	BloodParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(BloodParticle):reset(x, y)
	end, false)
	BloodParticle.BURST = factory(function(emitter, _index, x, y)
		emitter:recycle(BloodParticle):resetBurst(x, y)
	end, true)
end

function BloodParticle:init()
	Shrinking.init(self)
	self:color(0xCC0000)
	self.lifespan = f32(0.8)
	self.acc:set(0, 40)
end

function BloodParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan

	self._size = 4
	self.speed:set(0)
end

function BloodParticle:resetBurst(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(16, 32))
	self._size = 5

	self.left = f32(0.5)
end

function BloodParticle:update()
	Shrinking.update(self)
	local p = f32(self.left / self.lifespan)
	self.am = if p > f32(0.6) then (1 - p) * 2.5 else 1
end

return BloodParticle
