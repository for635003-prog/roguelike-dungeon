-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/FistSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested Burning, Soiled, Rotting, Rusted, Bright and Dark are made by one local function from
-- what they set: bolt, texture offset, emitter and blood; Bright then overrides zap.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local FistSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.FistSprite", MobSprite)

local Animation = J.MovieClip.Animation

local SLAM_TIME = f32(0.33)

function FistSprite:init()
	MobSprite.init(self)

	self.boltType = 0
	self.particles = nil

	local c = self:texOffset()

	self:texture(J.Assets.Sprites.FISTS)

	local frames = Class.make(J.TextureFilm, self._texture, 24, 17)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, c + 0, c + 0, c + 1)

	self.run = Class.make(Animation, 3, true)
	self.run:frames(frames, c + 0, c + 1)

	self._attack = Class.make(Animation, J.Jm.round(f32(1 / SLAM_TIME)), false)
	self._attack:frames(frames, c + 0)

	self._zap = Class.make(Animation, 8, false)
	self._zap:frames(frames, c + 0, c + 5, c + 6)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, c + 0, c + 2, c + 3, c + 4)

	self:play(self._idle)
end

function FistSprite:blood(): number
	return 0xFFFFDD34
end

-- abstract
function FistSprite:texOffset(): number
	error("FistSprite.texOffset is abstract", 2)
end

-- abstract
function FistSprite:createEmitter(): any
	error("FistSprite.createEmitter is abstract", 2)
end

function FistSprite:link(ch: any)
	MobSprite.link(self, ch)
	if self.particles == nil then
		self.particles = self:createEmitter()
	end
end

function FistSprite:update()
	MobSprite.update(self)

	if self.particles ~= nil then
		self.particles.visible = self.visible
	end
end

function FistSprite:die()
	MobSprite.die(self)
	if self.particles ~= nil then
		self.particles.on = false
	end
end

function FistSprite:kill()
	MobSprite.kill(self)
	if self.particles ~= nil then
		self.particles:killAndErase()
	end
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function FistSprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	MobSprite.attack(self, cell)

	self:jump(self.ch.pos, self.ch.pos, 9, SLAM_TIME, nil)
end

--different bolt, so overrides zap
-- zap(int cell); zap(cell, callback) is CharSprite's
function FistSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	J.MagicMissile.boltFromChar(self.parent, self.boltType, self, cell, function()
		self.ch:onZapComplete()
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function FistSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)
	if anim == self._attack then
		J.PixelScene.shake(4, f32(0.2))
	elseif anim == self._zap then
		self:idle()
	end
end

-- ---------- the nested fists ----------

-- a nested class: its bolt (set by an instance initializer, after FistSprite's constructor),
-- texture offset, emitter (a view factory and interval) and blood
local function variant(
	name: string,
	bolt: () -> any,
	offset: number,
	factory: () -> any,
	interval: number,
	blood: number
): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.FistSprite$" .. name, FistSprite)
	function cls:init()
		FistSprite.init(self)
		self.boltType = bolt()
	end
	function cls:texOffset(): number
		return offset
	end
	function cls:createEmitter(): any
		local emitter = self:emitter()
		emitter:pour(factory(), interval)
		return emitter
	end
	function cls:blood(): number
		return blood
	end
	FistSprite[name] = cls
	return cls
end

-- MagicMissile.X
local function bolt(name: string): () -> any
	return function(): any
		return J.MagicMissile[name]
	end
end

variant("Burning", bolt("FIRE"), 0, function()
	return J.FlameParticle.FACTORY
end, f32(0.06), 0xFFFFDD34)

variant("Soiled", bolt("FOLIAGE"), 10, function()
	return J.LeafParticle.GENERAL
end, f32(0.06), 0xFF7F5424)

-- MagicMissile.SPECK + Speck.TOXIC
variant(
	"Rotting",
	function(): any
		local MagicMissile, Speck = J.MagicMissile, J.Speck
		return MagicMissile.SPECK + Speck.TOXIC
	end,
	20,
	function()
		local Speck = J.Speck
		return Speck.factory(Speck.TOXIC)
	end,
	f32(0.25),
	0xFFB8BBA1
)

variant("Rusted", bolt("CORROSION"), 30, function()
	return J.CorrosionParticle.MISSILE
end, f32(0.06), 0xFF7F7F7F)

local Bright = variant("Bright", bolt("RAINBOW"), 40, function()
	return J.SparkParticle.STATIC
end, f32(0.06), 0xFFFFFFFF)

function Bright:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		FistSprite.zap(self, cell, ...)
		return
	end
	FistSprite.zap(self, cell, nil)
	self.ch:onZapComplete()
	self.parent:add(Class.make(J.Beam.LightRay, self:center(), J.CharSprite.raisedTileCenterToWorld(cell)))
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
end

variant("Dark", bolt("SHADOW"), 50, function()
	return J.ShadowParticle.MISSILE
end, f32(0.06), 0xFF4A2F53)

return FistSprite
