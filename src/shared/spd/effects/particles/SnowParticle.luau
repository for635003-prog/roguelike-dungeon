-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/SnowParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local SnowParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.SnowParticle", PixelParticle)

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

function SnowParticle.__clinit()
	SnowParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(SnowParticle):reset(x, y)
	end, false)
end

function SnowParticle:init()
	PixelParticle.init(self)
	self.speed:set(0, J.Random.Float(5, 8))
	self.lifespan = f32(1.2)
end

function SnowParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = f32(y - self.speed.y * self.lifespan)

	self.left = self.lifespan
end

function SnowParticle:update()
	PixelParticle.update(self)
	local p = f32(self.left / self.lifespan)
	self.am = (if p < 0.5 then p else 1 - p) * 1.5
end

return SnowParticle
