-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/SparkParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local SparkParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.SparkParticle", PixelParticle)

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

function SparkParticle.__clinit()
	SparkParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(SparkParticle):reset(x, y)
	end, true)
	SparkParticle.STATIC = factory(function(emitter, _index, x, y)
		emitter:recycle(SparkParticle):resetStatic(x, y)
	end, true)
end

function SparkParticle:init()
	PixelParticle.init(self)

	self:size(2)

	self.acc:set(0, 50)
end

function SparkParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y
	self._size = 5

	self.lifespan = J.Random.Float(f32(0.5), 1)
	self.left = self.lifespan

	self.speed:polar(-J.Random.Float(J.PointF.PI), J.Random.Float(20, 40))
end

function SparkParticle:resetStatic(x: number, y: number)
	self:reset(x, y)

	self.lifespan = J.Random.Float(f32(0.25), f32(0.5))
	self.left = self.lifespan

	self.acc:set(0, 0)
	self.speed:set(0, 0)
end

-- reached from an emitter's factory, so the tilemap exists; `width`/`height` are Visual's fields
function SparkParticle:resetAttracting(x: number, y: number, attracting: any)
	self:reset(x, y)

	self.lifespan = J.Random.Float(f32(0.2), f32(0.35))
	self.left = self.lifespan

	self.acc:set(0)
	self.speed:set(
		f32(f32(attracting.x + attracting._width / 2) - x),
		f32(f32(attracting.y + attracting._height / 2) - y)
	)
	self.speed:normalize():scale(J.DungeonTilemap.SIZE * 3)

	-- offset the particles slightly so they don't go too far outside of the cell
	self.x = f32(self.x - self.speed.x / 8)
	self.y = f32(self.y - self.speed.y / 8)
end

function SparkParticle:setMaxSize(value: number)
	self._size = value
end

function SparkParticle:update()
	PixelParticle.update(self)
	self:size(J.Random.Float(f32(f32(self._size * self.left) / self.lifespan)))
end

return SparkParticle
