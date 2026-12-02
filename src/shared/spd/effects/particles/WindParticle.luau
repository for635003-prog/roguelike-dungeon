-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/WindParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local WindParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.WindParticle", PixelParticle)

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

-- Java's statics `angle` and `speed` hide Visual's fields of those names inside WindParticle; here
-- they are `_angle` and `_speed` (docs/PORTING.md section 9)
WindParticle._angle = 0
WindParticle._speed = nil :: any

function WindParticle.__clinit()
	WindParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(WindParticle):reset(x, y)
	end, false)

	WindParticle._angle = J.Random.Float(J.PointF.PI2)
	WindParticle._speed = Class.make(J.PointF):polar(WindParticle._angle, 5)
end

function WindParticle:init()
	PixelParticle.init(self)

	self.lifespan = J.Random.Float(1, 2)
	self._size = J.Random.Float(3)
	self.scale:set(self._size)
end

function WindParticle:reset(x: number, y: number)
	self:revive()

	self.left = self.lifespan

	self.speed:set(WindParticle._speed)
	self.speed:scale(self._size)

	self.x = f32(x - f32(self.speed.x * self.lifespan) / 2)
	self.y = f32(y - f32(self.speed.y * self.lifespan) / 2)

	WindParticle._angle = f32(WindParticle._angle + J.Random.Float(f32(-0.1), f32(0.1)))
	WindParticle._speed = Class.make(J.PointF):polar(WindParticle._angle, 5)

	self.am = 0
end

function WindParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = (if p < 0.5 then p else 1 - p) * self._size * 0.2
end

-- ---------- WindParticle.Wind ----------

local Emitter = J.Emitter
local Wind = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.WindParticle$Wind", Emitter)
WindParticle.Wind = Wind

-- new Wind(int pos): made by a level's visuals, so a scene and the tilemap exist
function Wind:init(pos: number)
	Emitter.init(self)

	self._pos = pos

	local DungeonTilemap = J.DungeonTilemap
	local p = DungeonTilemap.tileToWorld(pos)
	self:pos(p.x, p.y, DungeonTilemap.SIZE, DungeonTilemap.SIZE)

	self:pour(WindParticle.FACTORY, 2.5)
end

function Wind:update()
	local heroFOV = J.Dungeon.level.heroFOV
	self.visible = self._pos < heroFOV.length and heroFOV[self._pos]
	if self.visible then
		Emitter.update(self)
	end
end

return WindParticle
