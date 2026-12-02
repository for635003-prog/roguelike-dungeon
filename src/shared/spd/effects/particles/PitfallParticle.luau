-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/PitfallParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Shrinking = J.PixelParticle.Shrinking
local PitfallParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.PitfallParticle", Shrinking)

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

function PitfallParticle.__clinit()
	PitfallParticle.FACTORY4 = factory(function(emitter, _index, x, y)
		emitter:recycle(PitfallParticle):reset(x, y, 4)
	end, false)
	PitfallParticle.FACTORY8 = factory(function(emitter, _index, x, y)
		emitter:recycle(PitfallParticle):reset(x, y, 8)
	end, false)
end

function PitfallParticle:init()
	Shrinking.init(self)

	self:color(0x000000)
	self.angle = J.Random.Float(-30, 30)
end

function PitfallParticle:reset(x: number, y: number, size: number)
	self:revive()

	self.x = x
	self.y = y

	self.lifespan = 1
	self.left = self.lifespan

	self._size = size
end

return PitfallParticle
