-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/WebParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local WebParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.WebParticle", PixelParticle)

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

function WebParticle.__clinit()
	WebParticle.FACTORY = factory(function(emitter, _index, x, y)
		for _ = 0, 2 do
			emitter:recycle(WebParticle):reset(x, y)
		end
	end, false)
end

function WebParticle:init()
	PixelParticle.init(self)

	self:color(0xCCCCCC)
	self.lifespan = 2
end

function WebParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan
	self.angle = J.Random.Float(360)
end

function WebParticle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = if p < 0.5 then p else 1 - p
	self.scale.y = 12 + p * 6
end

return WebParticle
