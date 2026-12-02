-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/PurpleParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local PurpleParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.PurpleParticle", PixelParticle)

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

function PurpleParticle.__clinit()
	PurpleParticle.MISSILE = factory(function(emitter, _index, x, y)
		emitter:recycle(PurpleParticle):reset(x, y)
	end, false)
	PurpleParticle.BURST = factory(function(emitter, _index, x, y)
		emitter:recycle(PurpleParticle):resetBurst(x, y)
	end, true)
end

function PurpleParticle:init()
	PixelParticle.init(self)

	self.lifespan = f32(0.5)
end

function PurpleParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.speed:set(J.Random.Float(-5, 5), J.Random.Float(-5, 5))

	self.left = self.lifespan
end

function PurpleParticle:resetBurst(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(16, 32))

	self.left = self.lifespan
end

function PurpleParticle:update()
	PixelParticle.update(self)
	-- alpha: 1 -> 0; size: 1 -> 5
	self.am = f32(self.left / self.lifespan)
	self:size(5 - self.am * 4)
	-- color: 0xFF0044 -> 0x220066
	self:color(J.ColorMath.interpolate(0x220066, 0xFF0044, self.am))
end

return PurpleParticle
