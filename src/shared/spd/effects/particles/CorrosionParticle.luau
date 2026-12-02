-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/CorrosionParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local CorrosionParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.CorrosionParticle", PixelParticle)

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

function CorrosionParticle.__clinit()
	CorrosionParticle.MISSILE = factory(function(emitter, _index, x, y)
		emitter:recycle(CorrosionParticle):resetMissile(x, y)
	end, false)
	CorrosionParticle.SPLASH = factory(function(emitter, _index, x, y)
		emitter:recycle(CorrosionParticle):resetSplash(x, y)
	end, false)
end

function CorrosionParticle:init()
	PixelParticle.init(self)
	self.lifespan = f32(0.6)
	self.acc:set(0, 30)
end

function CorrosionParticle:resetMissile(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan

	self.speed:polar(-J.Random.Float(J.PointF.PI), J.Random.Float(6))
end

function CorrosionParticle:resetSplash(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan

	self.speed:polar(J.Random.Float(J.PointF.PI), J.Random.Float(10, 20))
end

function CorrosionParticle:update()
	PixelParticle.update(self)
	-- alpha: 1 -> 0; size: 1 -> 4
	self.am = f32(self.left / self.lifespan)
	self:size(4 - self.am * 3)
	-- color: 0xAAAAAA -> 0xFF8800
	self:color(J.ColorMath.interpolate(0xFF8800, 0xAAAAAA, self.am))
end

return CorrosionParticle
