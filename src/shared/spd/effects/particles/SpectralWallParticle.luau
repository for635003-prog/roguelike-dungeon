-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/particles/SpectralWallParticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local PixelParticle = J.PixelParticle
local SpectralWallParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.particles.SpectralWallParticle", PixelParticle)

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

local function regionType(): number
	-- scale frequency roughly to the size of the bricks used
	local t = 1 + J.Jm.idiv(J.Dungeon.depth - 1, 5)
	return J.Jm.toInt(J.GameMath.gate(1, t, 5))
end

function SpectralWallParticle.__clinit()
	SpectralWallParticle.FACTORY = factory(function(emitter, _index, x, y)
		local t = regionType()
		-- some regions use fewer particles because they are bigger
		if t == 2 then
			-- 3/5 chance for a particle in prison
			if J.Random.Int(5) >= 3 then
				return
			end
		elseif t == 5 then
			-- 2/5 chance for a particle in halls
			if J.Random.Int(5) >= 2 then
				return
			end
		end
		emitter:recycle(SpectralWallParticle):reset(x, y)
	end, false)
end

function SpectralWallParticle:init()
	PixelParticle.init(self)

	self.type = 0 -- 1-5 for sewers - demon halls
	self.xScale, self.yScale = 0, 0

	self.lifespan = 3
	self.am = f32(0.6)
end

function SpectralWallParticle:reset(x: number, y: number)
	local Jm, ColorMath = J.Jm, J.ColorMath
	local round = Jm.round
	self:revive()

	self.type = regionType()

	self.x = x
	self.y = y

	self.left = self.lifespan

	local t = self.type
	if t == 1 then
		self.x = round(f32(x / 7)) * 7
		self.y = round(f32(y / 4)) * 4 - 6
		self.x = f32(self.x + f32(round(math.fmod(self.y, 8)) / 4 - 1))
		self:color(ColorMath.random(0xD4D4D4, 0xABABAB))
		self.xScale = 6
		self.yScale = 3
	elseif t == 2 then
		self.x = round(f32(x / 7)) * 7
		self.y = round(f32(y / 6)) * 6 - 6
		self.x = f32(self.x + f32(round(math.fmod(self.y, 8)) / 4 - 1))
		self:color(ColorMath.random(0xc4be9c, 0x9c927d))
		self.xScale = 6
		self.yScale = 5
	elseif t == 3 then
		self.y = f32(self.y - 6)
		local colorScale = f32(f32(math.fmod(self.x, 16) / 16) + f32(math.fmod(self.y, 16) / 16))
		if colorScale > 1 then
			colorScale = f32(2 - colorScale)
		end
		self:color(ColorMath.interpolate(0xb7b0a5, 0x6a6662, colorScale))
		self.xScale = 5
		self.yScale = 5
	elseif t == 4 then
		self.x = round(f32(x / 5)) * 5
		self.y = round(f32(y / 5)) * 5 - 6
		self.x = f32(self.x + f32(round(math.fmod(self.y, 16)) / 5 - 2))
		-- interpolate(float p, int... colors) with 0xd0bca3 as p: always the last colour
		self:color(ColorMath.interpolateColors(0xd0bca3, 0xa38d81))
		self.xScale = 4
		self.yScale = 4
	elseif t == 5 then
		self.x = round(f32(x / 4)) * 4
		self.y = round(f32(f32(y + 8) / 16)) * 16 - 14
		-- interpolate(float p, int... colors) with 0xa2947d as p: always the last colour
		self:color(ColorMath.interpolateColors(0xa2947d, 0x594847))
		self.xScale = 4
		self.yScale = 20
	end
end

function SpectralWallParticle:update()
	PixelParticle.update(self)
	local p = f32(self.left / self.lifespan)
	self.scale:set(p * self.xScale, p * self.yScale)
end

return SpectralWallParticle
