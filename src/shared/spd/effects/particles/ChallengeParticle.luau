-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/ChallengeParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Shrinking = J.PixelParticle.Shrinking
local ChallengeParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.ChallengeParticle", Shrinking)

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

function ChallengeParticle.__clinit()
	ChallengeParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(ChallengeParticle):reset(x, y)
	end, false)
end

function ChallengeParticle:init()
	Shrinking.init(self)
	self.lifespan = f32(0.6)
	self:color(0xFF0000)
end

function ChallengeParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan
	self._size = 8

	self.speed:set(J.Random.Float(-8, 8), J.Random.Float(-16, -32))
end

function ChallengeParticle:update()
	Shrinking.update(self)
	self.am = 1 - self.left / self.lifespan
end

return ChallengeParticle
