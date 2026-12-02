-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ElementalSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested Fire, NewbornFire, Frost, Shock and Chaos are made by one local function from what
-- they set: bolt, texture offset, emitter and blood; Shock and Chaos then override zap.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local ElementalSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ElementalSprite", MobSprite)

local Animation = J.MovieClip.Animation

function ElementalSprite:init()
	MobSprite.init(self)

	self.boltType = 0
	self.particles = nil

	local c = self:texOffset()

	self:texture(J.Assets.Sprites.ELEMENTAL)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 14)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, c + 0, c + 1, c + 2)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, c + 0, c + 1, c + 3)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, c + 4, c + 5, c + 6)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, c + 7, c + 8, c + 9, c + 10, c + 11, c + 12, c + 13, c + 12)

	self:play(self._idle)
end

function ElementalSprite:blood(): number
	return 0xFFFFBB33
end

-- abstract
function ElementalSprite:texOffset(): number
	error("ElementalSprite.texOffset is abstract", 2)
end

-- abstract
function ElementalSprite:createEmitter(): any
	error("ElementalSprite.createEmitter is abstract", 2)
end

function ElementalSprite:link(ch: any)
	MobSprite.link(self, ch)
	if self.particles == nil then
		self.particles = self:createEmitter()
	end
end

function ElementalSprite:update()
	MobSprite.update(self)

	if self.particles ~= nil then
		self.particles.visible = self.visible
	end
end

function ElementalSprite:die()
	MobSprite.die(self)
	if self.particles ~= nil then
		self.particles.on = false
	end
end

function ElementalSprite:kill()
	MobSprite.kill(self)
	if self.particles ~= nil then
		self.particles:killAndErase()
	end
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function ElementalSprite:zap(cell: number, ...: any)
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

function ElementalSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

-- ---------- the nested elementals ----------

-- a nested class: its bolt (set by an instance initializer, after ElementalSprite's constructor),
-- texture offset, emitter (a view factory and interval) and blood
local function variant(
	name: string,
	bolt: string?,
	offset: number,
	factory: () -> any,
	interval: number,
	blood: number
): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ElementalSprite$" .. name, ElementalSprite)
	if bolt ~= nil then
		function cls:init()
			ElementalSprite.init(self)
			self.boltType = J.MagicMissile[bolt]
		end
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
	ElementalSprite[name] = cls
	return cls
end

variant("Fire", "FIRE", 0, function()
	return J.FlameParticle.FACTORY
end, f32(0.06), 0xFFFFBB33)

variant("NewbornFire", "ELMO", 14, function()
	return J.ElmoParticle.FACTORY
end, f32(0.06), 0xFF85FFC8)

variant("Frost", "FROST", 28, function()
	return J.MagicMissile.MagicParticle.FACTORY
end, f32(0.06), 0xFF8EE3FF)

local Shock = variant("Shock", nil, 42, function()
	return J.SparkParticle.STATIC
end, f32(0.06), 0xFFFFFF85)

--different bolt, so overrides zap
function Shock:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		ElementalSprite.zap(self, cell, ...)
		return
	end
	ElementalSprite.zap(self, cell, nil)
	self.ch:onZapComplete()
	self.parent:add(Class.make(J.Beam.LightRay, self:center(), J.CharSprite.raisedTileCenterToWorld(cell)))
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
end

local Chaos = variant("Chaos", nil, 56, function()
	return J.RainbowParticle.BURST
end, f32(0.025), 0xFFE3E3E3)

function Chaos:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		ElementalSprite.zap(self, cell, ...)
		return
	end
	self:zap(cell, nil) --effectively super.super.zap
	--relies on cursed wand for effects
	self.ch:onZapComplete()
end

return ElementalSprite
