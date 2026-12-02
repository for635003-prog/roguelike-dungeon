-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/MagicMissile.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The four reset(type, from, to, callback) overloads are one reset: `from` is a cell, a Visual or a
-- PointF, `to` a cell, a Visual or a PointF. A cell is placed by DungeonTilemap (the tiles
-- package). The nested particle classes' factories are made in __clinit. ShamanParticle's
-- reset(x, y, endColor) and WhiteParticle's reset(x, y[, r, g, b]) are one reset each. The private
-- field `time` (the flight's) hides Emitter's `time` in Java; here it is `_time`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Emitter = J.Emitter
local MagicMissile = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile", Emitter)

local SPEED = 200

-- missile types
MagicMissile.MAGIC_MISSILE = 0
MagicMissile.FROST = 1
MagicMissile.FIRE = 2
MagicMissile.CORROSION = 3
MagicMissile.FOLIAGE = 4
MagicMissile.FORCE = 5
MagicMissile.BEACON = 6
MagicMissile.SHADOW = 7
MagicMissile.RAINBOW = 8
MagicMissile.EARTH = 9
MagicMissile.WARD = 10

MagicMissile.SHAMAN_RED = 11
MagicMissile.SHAMAN_BLUE = 12
MagicMissile.SHAMAN_PURPLE = 13
MagicMissile.SHAMAN_ELMO = 14
MagicMissile.ELMO = 15
MagicMissile.POISON = 16

MagicMissile.LIGHT_MISSILE = 17

MagicMissile.MAGIC_MISS_CONE = 100
MagicMissile.FROST_CONE = 101
MagicMissile.FIRE_CONE = 102
MagicMissile.CORROSION_CONE = 103
MagicMissile.FOLIAGE_CONE = 104
MagicMissile.FORCE_CONE = 105

MagicMissile.SHADOW_CONE = 107
MagicMissile.RAINBOW_CONE = 108
MagicMissile.EARTH_CONE = 109
MagicMissile.WARD_CONE = 110
MagicMissile.PURPLE_CONE = 111
MagicMissile.SPARK_CONE = 112
MagicMissile.BLOOD_CONE = 113
MagicMissile.POISON_CONE = 114

-- use SPECK + the constant of the Speck you want. e.g. MagicMissile.SPECK + Speck.TOXIC
MagicMissile.SPECK = 1000

function MagicMissile:init()
	Emitter.init(self)
	self.callback = nil
	self.to = nil
	self.sx = 0
	self.sy = 0
	self._time = 0
end

-- a missile type's size (nil: the type does not set one) and factory, and its pour interval
-- (EarthParticle here is the nested MagicMissile.EarthParticle, which hides the particles package's
-- in the original's source)
local function kind(type: number): (number?, any, number)
	local M = MagicMissile
	local P = function(name: string): any
		return J[name]
	end
	if type == M.FROST then
		return nil, M.MagicParticle.FACTORY, 0.01
	elseif type == M.FIRE then
		return 4, P("FlameParticle").FACTORY, 0.01
	elseif type == M.CORROSION then
		return 3, P("CorrosionParticle").MISSILE, 0.01
	elseif type == M.FOLIAGE then
		return 4, P("LeafParticle").GENERAL, 0.01
	elseif type == M.FORCE then
		return nil, M.SlowParticle.FACTORY, 0.01
	elseif type == M.BEACON then
		return nil, M.ForceParticle.FACTORY, 0.01
	elseif type == M.SHADOW then
		return 4, P("ShadowParticle").MISSILE, 0.01
	elseif type == M.RAINBOW then
		return 4, P("RainbowParticle").BURST, 0.01
	elseif type == M.EARTH then
		return 4, M.EarthParticle.FACTORY, 0.01
	elseif type == M.WARD then
		return 4, M.WardParticle.FACTORY, 0.01
	elseif type == M.SHAMAN_RED then
		return 2, M.ShamanParticle.RED, 0.01
	elseif type == M.SHAMAN_BLUE then
		return 2, M.ShamanParticle.BLUE, 0.01
	elseif type == M.SHAMAN_PURPLE then
		return 2, M.ShamanParticle.PURPLE, 0.01
	elseif type == M.SHAMAN_ELMO then
		return 2, M.ShamanParticle.ELMO, 0.01
	elseif type == M.ELMO then
		return 5, P("ElmoParticle").FACTORY, 0.01
	elseif type == M.POISON then
		return 3, P("PoisonParticle").MISSILE, 0.01
	elseif type == M.LIGHT_MISSILE then
		return 4, M.WhiteParticle.YELLOW, 0.01
	elseif type == M.MAGIC_MISS_CONE then
		return 10, M.WhiteParticle.FACTORY, 0.03
	elseif type == M.FROST_CONE then
		return 10, M.MagicParticle.FACTORY, 0.03
	elseif type == M.FIRE_CONE then
		return 10, P("FlameParticle").FACTORY, 0.03
	elseif type == M.CORROSION_CONE then
		return 10, P("CorrosionParticle").MISSILE, 0.03
	elseif type == M.FOLIAGE_CONE then
		return 10, P("LeafParticle").GENERAL, 0.03
	elseif type == M.FORCE_CONE then
		return 10, M.SlowParticle.FACTORY, 0.02
	elseif type == M.SHADOW_CONE then
		return 10, P("ShadowParticle").MISSILE, 0.03
	elseif type == M.RAINBOW_CONE then
		return 10, P("RainbowParticle").BURST, 0.03
	elseif type == M.EARTH_CONE then
		return 10, M.EarthParticle.FACTORY, 0.03
	elseif type == M.WARD_CONE then
		return 10, M.WardParticle.FACTORY, 0.03
	elseif type == M.PURPLE_CONE then
		return 10, P("PurpleParticle").MISSILE, 0.03
	elseif type == M.SPARK_CONE then
		return 10, P("SparkParticle").FACTORY, 0.03
	elseif type == M.BLOOD_CONE then
		return 10, P("BloodParticle").FACTORY, 0.03
	elseif type == M.POISON_CONE then
		return 10, P("PoisonParticle").MISSILE, 0.03
	end
	-- MAGIC_MISSILE and default
	return 4, M.WhiteParticle.FACTORY, 0.01
end

local function endpoint(v: any): any
	if type(v) == "number" then
		return J.DungeonTilemap.raisedTileCenterToWorld(v)
	elseif Class.isA(v, J.Visual) then
		return v:center()
	end
	return v
end

function MagicMissile:reset(type: number, from: any, to: any, callback: (() -> ())?)
	from = endpoint(from)
	to = endpoint(to)

	self.callback = callback

	self.to = to

	self.x = from.x
	self.y = from.y
	self.width = 0
	self.height = 0

	local PointF = J.PointF
	local d = PointF.diff(to, from)
	local speed = Class.make(PointF, d):normalize():scale(SPEED)
	self.sx = speed.x
	self.sy = speed.y
	self._time = f32(d:length() / SPEED)

	-- for now all specks share the same size and volume, this can easily be customized later if needed
	if type >= MagicMissile.SPECK then
		self:size(10)
		self:pour(J.Speck.factory(type - MagicMissile.SPECK), f32(0.02))
		self:revive()
		return
	end

	local size, factory, interval = kind(type)
	if size ~= nil then
		self:size(size)
	end
	self:pour(factory, f32(interval))

	self:revive()
end

function MagicMissile:size(size: number)
	self.x = f32(self.x - size / 2)
	self.y = f32(self.y - size / 2)
	self.width = size
	self.height = size
end

function MagicMissile:setSpeed(newSpeed: number)
	local PointF = J.PointF
	local d = PointF.diff(self.to, Class.make(PointF, self.x, self.y))
	local speed = Class.make(PointF, d):normalize():scale(newSpeed)
	self.sx = speed.x
	self.sy = speed.y
	self._time = f32(d:length() / newSpeed)
end

-- convenience method for the common case of a bolt going from a character to a tile or enemy
function MagicMissile.boltFromChar(group: any, type: number, sprite: any, to: number, callback: (() -> ())?): any
	local missile = group:recycle(MagicMissile)
	local Actor = J.Actor
	if Actor.findChar(to) ~= nil then
		missile:reset(type, sprite:center(), Actor.findChar(to).sprite:destinationCenter(), callback)
	else
		missile:reset(type, sprite, to, callback)
	end
	return missile
end

function MagicMissile:isFrozen(): boolean
	return false -- cannot be frozen
end

function MagicMissile:update()
	Emitter.update(self)
	if self.on then
		local d = J.Game.elapsed
		self.x = f32(self.x + f32(self.sx * d))
		self.y = f32(self.y + f32(self.sy * d))
		self._time = f32(self._time - d)
		if self._time <= 0 then
			self.on = false
			if self.callback ~= nil then
				self.callback()
			end
		end
	end
end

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

local PixelParticle = J.PixelParticle
local Shrinking = PixelParticle.Shrinking
local NAME = "com.shatteredpixel.shatteredpixeldungeon.effects.MagicMissile$"

-- ---------- MagicMissile.MagicParticle ----------

local MagicParticle = Class.new(NAME .. "MagicParticle", PixelParticle)
MagicMissile.MagicParticle = MagicParticle

function MagicParticle:init()
	PixelParticle.init(self)

	self:color(0x88CCFF)
	self.lifespan = f32(0.5)

	self.speed:set(J.Random.Float(-10, 10), J.Random.Float(-10, 10))
end

function MagicParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan
end

function MagicParticle:resetAttract(x: number, y: number)
	self:revive()

	--size = 8;
	self.left = self.lifespan

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(16, 32))
	self.x = f32(x - self.speed.x * self.lifespan)
	self.y = f32(y - self.speed.y * self.lifespan)
end

function MagicParticle:update()
	PixelParticle.update(self)
	-- alpha: 1 -> 0; size: 1 -> 4
	self.am = f32(self.left / self.lifespan)
	self:size(4 - self.am * 3)
end

-- ---------- MagicMissile.EarthParticle ----------

local EarthParticle = Class.new(NAME .. "EarthParticle", Shrinking)
MagicMissile.EarthParticle = EarthParticle

function EarthParticle:init()
	Shrinking.init(self)

	self.lifespan = f32(0.5)

	self.acc:set(0, 40)
end

function EarthParticle:reset(x: number, y: number)
	local Random, ColorMath = J.Random, J.ColorMath
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan
	self._size = 4

	if Random.Int(10) == 0 then
		self:color(ColorMath.random(0xFFF266, 0x80771A))
	else
		self:color(ColorMath.random(0x805500, 0x332500))
	end

	self.speed:set(Random.Float(-10, 10), Random.Float(-10, 10))
end

function EarthParticle:resetBurst(x: number, y: number)
	self:reset(x, y)

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(40, 60))
end

function EarthParticle:resetAttract(x: number, y: number)
	self:reset(x, y)

	self.speed:polar(J.Random.Float(J.PointF.PI2), J.Random.Float(24, 32))
	self.x = f32(x - self.speed.x * self.lifespan)
	self.y = f32(y - self.speed.y * self.lifespan)

	self.acc:set(0, 0)
end

-- ---------- MagicMissile.ShamanParticle ----------

local ShamanParticle = Class.new(NAME .. "ShamanParticle", EarthParticle)
MagicMissile.ShamanParticle = ShamanParticle

function ShamanParticle:init()
	EarthParticle.init(self)
	self.startColor = 0
	self.endColor = 0

	self.lifespan = f32(0.6)

	self.acc:set(0, 0)
end

-- reset(x, y, endColor); with no colour it is EarthParticle's reset(x, y)
function ShamanParticle:reset(x: number, y: number, endColor: number?)
	EarthParticle.reset(self, x, y)
	if endColor == nil then
		return
	end

	self:size(1)

	self.endColor = endColor
	self.startColor = J.ColorMath.random(0x805500, 0x332500)

	self.speed:set(J.Random.Float(-10, 10), J.Random.Float(-10, 10))
end

function ShamanParticle:update()
	EarthParticle.update(self)
	self:color(J.ColorMath.interpolate(self.endColor, self.startColor, f32(self.left / self.lifespan)))
end

-- ---------- MagicMissile.WhiteParticle ----------

local WhiteParticle = Class.new(NAME .. "WhiteParticle", PixelParticle)
MagicMissile.WhiteParticle = WhiteParticle

function WhiteParticle:init()
	PixelParticle.init(self)

	self.lifespan = f32(0.4)

	self.am = f32(0.5)
end

-- reset(x, y) and reset(x, y, r, g, b)
function WhiteParticle:reset(x: number, y: number, r: number?, g: number?, b: number?)
	if r ~= nil then
		self:reset(x, y)
		self:hardlight(r, g, b)
		return
	end
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan
	self:hardlight(1, 1, 1)
end

function WhiteParticle:resetWall(x: number, y: number)
	local round = J.Jm.round
	self:reset(x, y)

	self.lifespan = 2
	self.left = self.lifespan

	self.x = round(f32(x / 4)) * 4
	self.y = round(f32(y / 4)) * 4 - 6
	self.x = f32(self.x + f32(round(math.fmod(self.y, 16)) / 4 - 2))
end

function WhiteParticle:update()
	PixelParticle.update(self)
	-- size: 3 -> 0
	self:size(f32(self.left / self.lifespan) * 3)
end

-- ---------- MagicMissile.SlowParticle ----------

local SlowParticle = Class.new(NAME .. "SlowParticle", PixelParticle)
MagicMissile.SlowParticle = SlowParticle

function SlowParticle:init()
	PixelParticle.init(self)
	self.emitter = nil

	self.lifespan = f32(0.6)

	self:color(0x664422)
	self:size(2)
end

function SlowParticle:reset(x: number, y: number, emitter: any)
	self:revive()

	self.x = x
	self.y = y
	self.emitter = emitter

	self.left = self.lifespan

	self.acc:set(0)
	self.speed:set(J.Random.Float(-20, 20), J.Random.Float(-20, 20))
end

function SlowParticle:update()
	PixelParticle.update(self)

	self.am = f32(self.left / self.lifespan)
	self.acc:set(f32(f32(self.emitter.x - self.x) * 10), f32(f32(self.emitter.y - self.y) * 10))
end

-- ---------- MagicMissile.ForceParticle ----------

local ForceParticle = Class.new(NAME .. "ForceParticle", Shrinking)
MagicMissile.ForceParticle = ForceParticle

-- reset(int index, float x, float y), beside PixelParticle's reset(x, y, color, size, lifespan)
function ForceParticle:reset(index: number, x: number, y: number)
	Shrinking.reset(self, x, y, J.ColorMath.interpolate(0xFFCC99, 0xBB4411, J.Random.Float()), 8, f32(0.5))

	self.speed:polar(f32(f32(J.PointF.PI2 / 8) * index), 12)
	self.x = f32(self.x - self.speed.x * self.lifespan)
	self.y = f32(self.y - self.speed.y * self.lifespan)
end

function ForceParticle:update()
	Shrinking.update(self)
	self.am = f32(1 - f32(self.left / self.lifespan)) / 2
end

-- ---------- MagicMissile.WardParticle ----------

local WardParticle = Class.new(NAME .. "WardParticle", Shrinking)
MagicMissile.WardParticle = WardParticle

function WardParticle:init()
	Shrinking.init(self)

	self.lifespan = f32(0.6)

	self:color(0x8822FF)
end

function WardParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan
	self._size = 8
end

function WardParticle:resetUp(x: number, y: number)
	self:reset(x, y)

	self.speed:set(J.Random.Float(-8, 8), J.Random.Float(-32, -48))
end

function WardParticle:update()
	Shrinking.update(self)

	self.am = 1 - self.left / self.lifespan
end

function MagicMissile.__clinit()
	local ColorMath = J.ColorMath

	MagicParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(MagicParticle):reset(x, y)
	end, true)
	MagicParticle.ATTRACTING = factory(function(emitter, _index, x, y)
		emitter:recycle(MagicParticle):resetAttract(x, y)
	end, true)

	EarthParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(EarthParticle):reset(x, y)
	end, false)
	EarthParticle.BURST = factory(function(emitter, _index, x, y)
		emitter:recycle(EarthParticle):resetBurst(x, y)
	end, false)
	EarthParticle.ATTRACT = factory(function(emitter, _index, x, y)
		emitter:recycle(EarthParticle):resetAttract(x, y)
	end, false)

	ShamanParticle.RED = factory(function(emitter, _index, x, y)
		emitter:recycle(ShamanParticle):reset(x, y, ColorMath.random(0xFF4D4D, 0x801A1A))
	end, false)
	ShamanParticle.BLUE = factory(function(emitter, _index, x, y)
		emitter:recycle(ShamanParticle):reset(x, y, ColorMath.random(0x6699FF, 0x1A3C80))
	end, false)
	ShamanParticle.PURPLE = factory(function(emitter, _index, x, y)
		emitter:recycle(ShamanParticle):reset(x, y, ColorMath.random(0xBB33FF, 0x5E1A80))
	end, false)
	ShamanParticle.ELMO = factory(function(emitter, _index, x, y)
		emitter:recycle(ShamanParticle):reset(x, y, ColorMath.random(0x66EE99, 0x22EE66))
	end, true)

	WhiteParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(WhiteParticle):reset(x, y)
	end, true)
	WhiteParticle.YELLOW = factory(function(emitter, _index, x, y)
		emitter:recycle(WhiteParticle):reset(x, y, 1, 1, f32(0.25))
	end, true)
	WhiteParticle.WALL = factory(function(emitter, _index, x, y)
		emitter:recycle(WhiteParticle):resetWall(x, y)
	end, true)

	SlowParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(SlowParticle):reset(x, y, emitter)
	end, true)

	ForceParticle.FACTORY = factory(function(emitter, index, x, y)
		emitter:recycle(ForceParticle):reset(index, x, y)
	end, true)

	WardParticle.FACTORY = factory(function(emitter, _index, x, y)
		emitter:recycle(WardParticle):reset(x, y)
	end, true)
	WardParticle.UP = factory(function(emitter, _index, x, y)
		emitter:recycle(WardParticle):resetUp(x, y)
	end, true)
end

return MagicMissile
