-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/LeafParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Shrinking = J.PixelParticle.Shrinking
local LeafParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.LeafParticle", Shrinking)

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

LeafParticle.color1 = 0
LeafParticle.color2 = 0

function LeafParticle.__clinit()
	LeafParticle.GENERAL = factory(function(emitter, _index, x, y)
		local p = emitter:recycle(LeafParticle)
		p:color(J.ColorMath.random(0x004400, 0x88CC44))
		p:reset(x, y)
	end, false)
	LeafParticle.LEVEL_SPECIFIC = factory(function(emitter, _index, x, y)
		local p = emitter:recycle(LeafParticle)
		local level = J.Dungeon.level
		p:color(J.ColorMath.random(level.color1, level.color2))
		p:reset(x, y)
	end, false)
end

function LeafParticle:init()
	Shrinking.init(self)

	self.lifespan = f32(1.2)
	self.acc:set(0, 25)
end

function LeafParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.speed:set(J.Random.Float(-8, 8), -20)

	self.left = self.lifespan
	self._size = J.Random.Float(2, 3)
end

return LeafParticle
