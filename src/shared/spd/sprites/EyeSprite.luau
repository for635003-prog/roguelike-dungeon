-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/EyeSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The casts `((Eye)ch)` read and call the char as it is.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local EyeSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.EyeSprite", MobSprite)

local Animation = J.MovieClip.Animation

function EyeSprite:init()
	MobSprite.init(self)

	self.zapPos = 0
	self.charging = nil
	self.chargeParticles = nil

	self:texture(J.Assets.Sprites.EYE)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 18)

	self._idle = Class.make(Animation, 8, true)
	self._idle:frames(frames, 0, 1, 2)

	self.charging = Class.make(Animation, 12, true)
	self.charging:frames(frames, 3, 4)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 5, 6)

	self._attack = Class.make(Animation, 8, false)
	self._attack:frames(frames, 4, 3)
	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, 7, 8, 9)

	self:play(self._idle)
end

function EyeSprite:link(ch: any)
	MobSprite.link(self, ch)

	self.chargeParticles = self:centerEmitter()
	self.chargeParticles.autoKill = false
	self.chargeParticles:pour(J.MagicMissile.MagicParticle.ATTRACTING, f32(0.05))
	self.chargeParticles.on = false

	if ch.beamCharged then
		self:play(self.charging)
	end
end

function EyeSprite:update()
	MobSprite.update(self)
	if self.chargeParticles ~= nil then
		self.chargeParticles:pos(self:center())
		self.chargeParticles.visible = self.visible
	end
end

function EyeSprite:die()
	MobSprite.die(self)
	if self.chargeParticles ~= nil then
		self.chargeParticles.on = false
	end
end

function EyeSprite:kill()
	MobSprite.kill(self)
	if self.chargeParticles ~= nil then
		self.chargeParticles:killAndErase()
	end
end

function EyeSprite:charge(pos: number)
	self:turnTo(self.ch.pos, pos)
	self:play(self.charging)
	if self.visible then
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
	end
end

-- play(Animation anim); play(anim, force) is MovieClip's
function EyeSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	if self.chargeParticles ~= nil then
		self.chargeParticles.on = anim == self.charging
	end
	MobSprite.play(self, anim)
end

-- zap(int pos); zap(pos, callback) is CharSprite's
function EyeSprite:zap(pos: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, pos, ...)
		return
	end
	self.zapPos = pos
	MobSprite.zap(self, pos)
end

function EyeSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)

	if anim == self._zap then
		self:idle()
		local Actor = J.Actor
		if Actor.findChar(self.zapPos) ~= nil then
			self.parent:add(Class.make(J.Beam.DeathRay, self:center(), Actor.findChar(self.zapPos).sprite:center()))
		else
			self.parent:add(
				Class.make(J.Beam.DeathRay, self:center(), J.CharSprite.raisedTileCenterToWorld(self.zapPos))
			)
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
		self.ch:deathGaze()
		self.ch:next()
	elseif anim == self._die then
		self.chargeParticles:killAndErase()
	end
end

return EyeSprite
