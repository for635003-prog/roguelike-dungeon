-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/ShaftParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local ShaftParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.ShaftParticle", PixelParticle)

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

function ShaftParticle.__clinit()
	ShaftParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(ShaftParticle):reset(x, y)
	end, true)
end

function ShaftParticle:init()
	PixelParticle.init(self)

	self.lifespan = f32(1.2)
	self.speed:set(0, -6)

	self.offs = 0
end

function ShaftParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.offs = -J.Random.Float(self.lifespan)
	self.left = f32(self.lifespan - self.offs)
end

function ShaftParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = if p < 0.5 then p else 1 - p
	self.scale.x = (1 - p) * 4
	self.scale.y = 16 + (1 - p) * 16
end

return ShaftParticle
