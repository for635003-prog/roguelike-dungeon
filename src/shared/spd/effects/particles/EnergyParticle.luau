-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/EnergyParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local EnergyParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.EnergyParticle", PixelParticle)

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

function EnergyParticle.__clinit()
	EnergyParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(EnergyParticle):reset(x, y)
	end, true)
end

function EnergyParticle:init()
	PixelParticle.init(self)

	self.lifespan = 1
	self:color(0xFFFFAA)

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(24, 32))
end

function EnergyParticle:reset(x: number, y: number)
	self:revive()

	self.left = self.lifespan

	self.x = f32(x - self.speed.x * self.lifespan)
	self.y = f32(y - self.speed.y * self.lifespan)
end

function EnergyParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = if p < 0.5 then p * p * 4 else (1 - p) * 2
	self:size(J.Random.Float(f32(f32(5 * self.left) / self.lifespan)))
end

return EnergyParticle
