-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Speck.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- factory(type) and factory(type, lightMode) are one factory(type, lightMode?). The first factory
-- made for a type is kept whatever its light mode, as in the original. BUBBLE's scale is aligned
-- by PixelScene.align (at PixelScene's zoom: with no scene made, zoom 0, it is NaN, as in Java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Speck = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Speck", Image)

Speck.HEALING = 0
Speck.STAR = 1
Speck.LIGHT = 2
Speck.QUESTION = 3
Speck.UP = 4
Speck.SCREAM = 5
Speck.BONE = 6
Speck.WOOL = 7
Speck.ROCK = 8
Speck.NOTE = 9
Speck.CHANGE = 10
Speck.HEART = 11
Speck.BUBBLE = 12
Speck.STEAM = 13
Speck.COIN = 14
Speck.DOWN = 15

Speck.DISCOVER = 101
Speck.EVOKE = 102
Speck.MASK = 103
Speck.CROWN = 104
Speck.RATTLE = 105
Speck.JET = 106
Speck.TOXIC = 107
Speck.CORROSION = 108
Speck.PARALYSIS = 109
Speck.DUST = 110
Speck.STENCH = 111
Speck.FORGE = 112
Speck.CONFUSION = 113
Speck.RED_LIGHT = 114
Speck.CALM = 115
Speck.SMOKE = 116
Speck.STORM = 117
Speck.INFERNO = 118
Speck.BLIZZARD = 119
Speck.YELLOW_LIGHT = 120
Speck.BLUE_LIGHT = 121

local SIZE = 7

local S = Speck
local film: any = nil
local factories: any = nil

-- the frame each derived type borrows from specks.png
local FRAME_OF = {
	[S.DISCOVER] = S.LIGHT,
	[S.RED_LIGHT] = S.LIGHT,
	[S.YELLOW_LIGHT] = S.LIGHT,
	[S.BLUE_LIGHT] = S.LIGHT,
	[S.EVOKE] = S.STAR,
	[S.MASK] = S.STAR,
	[S.CROWN] = S.STAR,
	[S.FORGE] = S.STAR,
	[S.RATTLE] = S.BONE,
	[S.JET] = S.STEAM,
	[S.TOXIC] = S.STEAM,
	[S.CORROSION] = S.STEAM,
	[S.PARALYSIS] = S.STEAM,
	[S.STENCH] = S.STEAM,
	[S.CONFUSION] = S.STEAM,
	[S.STORM] = S.STEAM,
	[S.DUST] = S.STEAM,
	[S.SMOKE] = S.STEAM,
	[S.BLIZZARD] = S.STEAM,
	[S.INFERNO] = S.STEAM,
	[S.CALM] = S.SCREAM,
}

function Speck:init()
	Image.init(self)

	self.type = 0
	self.lifespan = 0
	self.left = 0

	self:texture(J.Assets.Effects.SPECKS)
	if film == nil then
		film = Class.make(J.TextureFilm, self._texture, SIZE, SIZE)
	end

	self.origin:set(SIZE / 2)
end

function Speck:image(type: number): any
	self:reset(0, 0, 0, type)

	self.lifespan = math.huge
	self.left = self.lifespan
	self.type = -1

	self:resetColor()
	self.scale:set(1)
	self.speed:set(0)
	self.acc:set(0)
	self.angle = 0
	self.angularSpeed = 0

	return self
end

-- the gases' shared look: a hardlight, a turn, a random angle and 1-3 s of life
local function gas(self: any, color: number, angularSpeed: number)
	self:hardlight(color)
	self.angularSpeed = angularSpeed
	self.angle = J.Random.Float(360)
	self.lifespan = J.Random.Float(1, 3)
end

-- selene: allow(if_same_then_else)
function Speck:reset(index: number, x: number, y: number, type: number)
	local Random, PointF = J.Random, J.PointF
	local PI = PointF.PI
	self:revive()

	self.type = type
	self:frame(film:get(FRAME_OF[type] or type))

	self.x = f32(x - self.origin.x)
	self.y = f32(y - self.origin.y)

	self:resetColor()
	self.scale:set(1)
	self.speed:set(0)
	self.acc:set(0)
	self.angle = 0
	self.angularSpeed = 0

	if type == S.HEALING then
		self.speed:set(0, -20)
		self.lifespan = 1
	elseif type == S.STAR then
		self.speed:polar(Random.Float(PointF.PI2), Random.Float(128))
		self.acc:set(0, 128)
		self.angle = Random.Float(360)
		self.angularSpeed = Random.Float(-360, 360)
		self.lifespan = 1
	elseif type == S.FORGE then
		self.speed:polar(Random.Float(-PI), Random.Float(64))
		self.acc:set(0, 128)
		self.angle = Random.Float(360)
		self.angularSpeed = Random.Float(-360, 360)
		self.lifespan = f32(0.51)
	elseif type == S.EVOKE then
		self.speed:polar(Random.Float(-PI), 50)
		self.acc:set(0, 50)
		self.angle = Random.Float(360)
		self.angularSpeed = Random.Float(-180, 180)
		self.lifespan = 1
	elseif type == S.MASK then
		self.speed:polar(f32(f32(index * PI) / 5), 50)
		self.acc:set(-self.speed.x, -self.speed.y)
		self.angle = index * 36
		self.angularSpeed = 360
		self.lifespan = 1
	elseif type == S.CROWN then
		self.acc:set(if index % 2 == 0 then Random.Float(-512, -256) else Random.Float(256, 512), 0)
		self.angularSpeed = if self.acc.x < 0 then -180 else 180
		--acc.set( -speed.x, 0 );
		self.lifespan = f32(0.5)
	elseif type == S.RED_LIGHT or type == S.YELLOW_LIGHT or type == S.BLUE_LIGHT then
		self:tint(if type == S.RED_LIGHT then 0xFFCC0000 elseif type == S.YELLOW_LIGHT then 0xFFDDDD00 else 0xFF00CCFF)
		self.angle = Random.Float(360)
		self.angularSpeed = 90
		self.lifespan = 1
	elseif type == S.LIGHT then
		self.angle = Random.Float(360)
		self.angularSpeed = 90
		self.lifespan = 1
	elseif type == S.DISCOVER then
		self.angle = Random.Float(360)
		self.angularSpeed = 90
		self.lifespan = f32(0.5)
		self.am = 0
	elseif type == S.QUESTION then
		self.lifespan = f32(0.8)
	elseif type == S.UP then
		self.speed:set(0, -20)
		self.lifespan = 1
	elseif type == S.DOWN then
		self.speed:set(0, 20)
		self.lifespan = 1
	elseif type == S.CALM or type == S.SCREAM then
		if type == S.CALM then
			self:color(0, 1, 1)
		end
		self.lifespan = f32(0.9)
	elseif type == S.BONE then
		self.lifespan = f32(0.2)
		self.speed:polar(Random.Float(PointF.PI2), f32(24 / self.lifespan))
		self.acc:set(0, 128)
		self.angle = Random.Float(360)
		self.angularSpeed = 360
	elseif type == S.RATTLE then
		self.lifespan = f32(0.5)
		self.speed:set(0, -100)
		self.acc:set(0, f32(f32(-2 * self.speed.y) / self.lifespan))
		self.angle = Random.Float(360)
		self.angularSpeed = 360
	elseif type == S.WOOL then
		self.lifespan = f32(0.5)
		self.speed:set(0, -50)
		self.angle = Random.Float(360)
		self.angularSpeed = Random.Float(-360, 360)
	elseif type == S.ROCK then
		self.angle = Random.Float(360)
		self.angularSpeed = Random.Float(-360, 360)
		self.scale:set(Random.Float(1, 2))
		self.speed:set(0, 64)
		self.lifespan = f32(0.2)
		self.y = f32(self.y - f32(self.speed.y * self.lifespan))
	elseif type == S.NOTE then
		self.angularSpeed = Random.Float(-30, 30)
		self.speed:polar(f32(f32(self.angularSpeed - 90) * PointF.G2R), 30)
		self.lifespan = 1
	elseif type == S.CHANGE then
		self.angle = Random.Float(360)
		self.speed:polar(f32(f32(self.angle - 90) * PointF.G2R), Random.Float(4, 12))
		self.lifespan = f32(1.5)
	elseif type == S.HEART then
		self.speed:set(Random.IntRange(-10, 10), -40)
		self.angularSpeed = Random.Float(-45, 45)
		self.lifespan = 1
	elseif type == S.BUBBLE then
		self.speed:set(0, -15)
		local s = Random.Float(f32(0.8), 1)
		self.scale:set(J.PixelScene.align(s))
		self.lifespan = Random.Float(f32(0.8), f32(1.5))
	elseif type == S.STEAM then
		self.speed.y = -Random.Float(10, 15)
		self.angularSpeed = Random.Float(180)
		self.angle = Random.Float(360)
		self.lifespan = 1
	elseif type == S.JET then
		self.speed.y = 32
		self.acc.y = -64
		self.angularSpeed = Random.Float(180, 360)
		self.angle = Random.Float(360)
		self.lifespan = f32(0.5)
	elseif type == S.TOXIC then
		gas(self, 0x50FF60, 30)
	elseif type == S.CORROSION then
		gas(self, 0xAAAAAA, 30)
	elseif type == S.PARALYSIS then
		gas(self, 0xFFFF66, -30)
	elseif type == S.STENCH then
		gas(self, 0x003300, -30)
	elseif type == S.CONFUSION then
		gas(self, bit32.bor(Random.Int(0x1000000), 0x000080), Random.Float(-20, 20))
	elseif type == S.STORM then
		gas(self, 0x8AD8D8, Random.Float(-20, 20))
	elseif type == S.INFERNO then
		gas(self, 0xEE7722, Random.Float(200, 300) * (if Random.Int(2) == 0 then -1 else 1))
	elseif type == S.BLIZZARD then
		gas(self, 0xFFFFFF, Random.Float(200, 300) * (if Random.Int(2) == 0 then -1 else 1))
	elseif type == S.SMOKE then
		self:hardlight(0x000000)
		self.angularSpeed = 30
		self.angle = Random.Float(360)
		self.lifespan = Random.Float(1, f32(1.5))
	elseif type == S.DUST then
		self:hardlight(0xFFFF66)
		self.angle = Random.Float(360)
		self.speed:polar(Random.Float(PointF.PI2), Random.Float(16, 48))
		self.lifespan = f32(0.5)
	elseif type == S.COIN then
		self.speed:polar(f32(-PI * Random.Float(f32(0.3), f32(0.7))), Random.Float(48, 96))
		self.acc.y = 256
		self.lifespan = f32(f32(-self.speed.y / self.acc.y) * 2)
	end

	self.left = self.lifespan
end

local F02, F05, F09 = f32(0.2), f32(0.5), f32(0.9)

-- selene: allow(if_same_then_else)
function Speck:update()
	Image.update(self)

	self.left = f32(self.left - J.Game.elapsed)
	if self.left <= 0 then
		self:kill()
		return
	end

	local p = f32(1 - f32(self.left / self.lifespan)) -- 0 -> 1
	local type = self.type
	local sqrt = math.sqrt
	-- p mirrored at the middle: 0 -> 0.5 -> 0
	local mid = if p < F05 then p else 1 - p

	if type == S.STAR or type == S.FORGE then
		self.scale:set(1 - p)
		self.am = if p < F02 then p * 5 else (1 - p) * 1.25
	elseif type == S.MASK or type == S.CROWN then
		self.am = 1 - p * p
	elseif type == S.EVOKE or type == S.HEALING then
		self.am = if p < F05 then 1 else 2 - p * 2
	elseif type == S.RED_LIGHT or type == S.YELLOW_LIGHT or type == S.BLUE_LIGHT or type == S.LIGHT then
		self.am = self.scale:set(if p < F02 then p * 5 else (1 - p) * 1.25).x
	elseif type == S.DISCOVER then
		self.am = 1 - p
		self.scale:set(mid * 2)
	elseif type == S.QUESTION then
		self.scale:set(f32(sqrt(mid) * 3))
	elseif type == S.UP or type == S.DOWN then
		self.scale:set(f32(sqrt(mid) * 2))
	elseif type == S.CALM or type == S.SCREAM then
		self.am = f32(sqrt(mid * 2))
		self.scale:set(p * 7)
	elseif type == S.BONE or type == S.RATTLE then
		self.am = if p < F09 then 1 else (1 - p) * 10
	elseif type == S.ROCK then
		self.am = if p < F02 then p * 5 else 1
	elseif type == S.NOTE then
		self.am = 1 - p * p
	elseif type == S.WOOL then
		self.scale:set(1 - p)
	elseif type == S.CHANGE then
		self.am = f32(sqrt(mid * 2))
		self.scale.y = f32((1 + p) * 0.5)
		self.scale.x = f32(self.scale.y * f32(math.cos(self.left * 15)))
	elseif type == S.HEART then
		self.scale:set(1 - p)
		self.am = 1 - p * p
	elseif type == S.BUBBLE then
		self.am = if p < F02 then p * 5 else 1
	elseif
		type == S.STEAM
		or type == S.TOXIC
		or type == S.PARALYSIS
		or type == S.CONFUSION
		or type == S.STORM
		or type == S.BLIZZARD
		or type == S.INFERNO
		or type == S.DUST
	then
		self.am = f32(sqrt(mid * 0.5))
		self.scale:set(1 + p)
	elseif type == S.CORROSION or type == S.STENCH or type == S.SMOKE then
		if type == S.CORROSION then
			self:hardlight(J.ColorMath.interpolate(0xAAAAAA, 0xFF8800, p))
		end
		self.am = f32(sqrt(mid))
		self.scale:set(1 + p)
	elseif type == S.JET then
		self.am = mid * 2
		self.scale:set(p * 1.5)
	elseif type == S.COIN then
		self.scale.x = f32(math.cos(self.left * 5))
		local v = (math.abs(self.scale.x) + 1) * 0.5
		self.rm, self.gm, self.bm = v, v, v
		self.am = if p < F09 then 1 else (1 - p) * 10
	end
end

-- an Emitter.Factory that makes specks of the type
function Speck.factory(type: number, lightMode: boolean?): any
	if factories == nil then
		factories = Class.make(J.SparseArray)
	end
	local factory = factories:get(type)
	if factory == nil then
		local light = lightMode == true
		factory = Class.make(J.Emitter.Factory)
		factory.emit = function(_self: any, emitter: any, index: number, x: number, y: number)
			local p = emitter:recycle(Speck)
			p:reset(index, x, y, type)
		end
		factory.lightMode = function(): boolean
			return light
		end
		factories:put(type, factory)
	end
	return factory
end

return Speck
