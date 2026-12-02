-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/SacrificialParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Shrinking = J.PixelParticle.Shrinking
local SacrificialParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.SacrificialParticle", Shrinking)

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

function SacrificialParticle.__clinit()
	SacrificialParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(SacrificialParticle):reset(x, y)
	end, true)
end

function SacrificialParticle:init()
	Shrinking.init(self)

	self:color(0x4488EE)
	self.lifespan = f32(0.6)

	self.acc:set(0, -100)
end

function SacrificialParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = f32(y - 4)

	self.left = self.lifespan

	self._size = 4
	self.speed:set(0)
end

function SacrificialParticle:update()
	Shrinking.update(self)
	local p = f32(self.left / self.lifespan)
	self.am = if p > f32(0.75) then (1 - p) * 4 else 1
end

return SacrificialParticle
