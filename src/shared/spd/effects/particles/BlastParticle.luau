-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/BlastParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Shrinking = J.PixelParticle.Shrinking
local BlastParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.BlastParticle", Shrinking)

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

function BlastParticle.__clinit()
	BlastParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(BlastParticle):reset(x, y)
	end, true)
end

function BlastParticle:init()
	Shrinking.init(self)
	self:color(0xEE7722)
	self.acc:set(0, 50)
end

function BlastParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.lifespan = J.Random.Float()
	self.left = self.lifespan
	self._size = 8
	self.speed:polar(-J.Random.Float(J.PointF.PI), J.Random.Float(32, 64))
end

function BlastParticle:update()
	Shrinking.update(self)
	self.am = if self.left > f32(0.8) then (1 - self.left) * 5 else 1
end

return BlastParticle
