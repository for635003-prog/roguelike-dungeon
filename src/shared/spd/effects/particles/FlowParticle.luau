-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/FlowParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local FlowParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.FlowParticle", PixelParticle)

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

function FlowParticle.__clinit()
	FlowParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(FlowParticle):reset(x, y)
	end, false)
end

function FlowParticle:init()
	PixelParticle.init(self)

	self.lifespan = f32(0.6)
	self.acc:set(0, 32)
	self.angularSpeed = J.Random.Float(-360, 360)
end

function FlowParticle:reset(x: number, y: number)
	self:revive()

	self.left = self.lifespan

	self.x = x
	self.y = y

	self.am = 0
	self:size(0)
	self.speed:set(0)
end

function FlowParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = (if p < 0.5 then p else 1 - p) * 0.6
	self:size((1 - p) * 4)
end

-- ---------- FlowParticle.Flow ----------

local Emitter = J.Emitter
local Flow = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.FlowParticle$Flow", Emitter)
FlowParticle.Flow = Flow

-- new Flow(int pos): made by a level's visuals, so a scene and the tilemap exist
function Flow:init(pos: number)
	Emitter.init(self)

	self._pos = pos

	local DungeonTilemap = J.DungeonTilemap
	local p = DungeonTilemap.tileToWorld(pos)
	self:pos(p.x, p.y + DungeonTilemap.SIZE - 1, DungeonTilemap.SIZE, 0)

	self:pour(FlowParticle.FACTORY, 0.05)
end

function Flow:update()
	local heroFOV = J.Dungeon.level.heroFOV
	self.visible = self._pos < heroFOV.length and heroFOV[self._pos]
	if self.visible then
		Emitter.update(self)
	end
end

return FlowParticle
