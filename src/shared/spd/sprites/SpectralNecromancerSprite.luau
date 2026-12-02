-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SpectralNecromancerSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local SpectralNecromancerSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SpectralNecromancerSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SpectralNecromancerSprite:init()
	MobSprite.init(self)

	self.charging = nil
	self.summoningParticles = nil

	self:texture(J.Assets.Sprites.NECRO)
	local film = Class.make(J.TextureFilm, self._texture, 16, 16)

	local c = 16

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, c + 0, c + 0, c + 0, c + 1, c + 0, c + 0, c + 0, c + 0, c + 1)

	self.run = Class.make(Animation, 8, true)
	self.run:frames(film, c + 0, c + 0, c + 0, c + 2, c + 3, c + 4)

	self._zap = Class.make(Animation, 10, false)
	self._zap:frames(film, c + 5, c + 6, c + 7, c + 8)

	self.charging = Class.make(Animation, 5, true)
	self.charging:frames(film, c + 7, c + 8)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(film, c + 9, c + 10, c + 11, c + 12)

	self._attack = self._zap:clone()

	self:idle()
end

function SpectralNecromancerSprite:link(ch: any)
	MobSprite.link(self, ch)
	if Class.isA(ch, J.Necromancer) and ch.summoning then
		self:zap(ch.summoningPos)
	end
end

function SpectralNecromancerSprite:update()
	MobSprite.update(self)
	if self.summoningParticles ~= nil and self.ch.summoningPos ~= -1 then
		self.summoningParticles.visible = J.Dungeon.level.heroFOV[self.ch.summoningPos]
	end
end

function SpectralNecromancerSprite:die()
	MobSprite.die(self)
	if self.summoningParticles ~= nil then
		self.summoningParticles.on = false
		self.summoningParticles = nil
	end
end

function SpectralNecromancerSprite:kill()
	MobSprite.kill(self)
	if self.summoningParticles ~= nil then
		self.summoningParticles.on = false
		self.summoningParticles = nil
	end
end

function SpectralNecromancerSprite:cancelSummoning()
	if self.summoningParticles ~= nil then
		self.summoningParticles.on = false
		self.summoningParticles = nil
	end
end

function SpectralNecromancerSprite:finishSummoning()
	if self.summoningParticles.visible then
		J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
		self.summoningParticles:burst(J.ShadowParticle.CURSE, 5)
	else
		self.summoningParticles.on = false
	end
	self.summoningParticles = nil
	self:idle()
end

function SpectralNecromancerSprite:charge()
	self:play(self.charging)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function SpectralNecromancerSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)
	local ch = self.ch
	if Class.isA(ch, J.Necromancer) and ch.summoning then
		if self.summoningParticles ~= nil then
			self.summoningParticles.on = false
		end
		self.summoningParticles = J.CellEmitter.get(ch.summoningPos)
		self.summoningParticles:pour(J.ShadowParticle.MISSILE, f32(0.1))
		self.summoningParticles.visible = J.Dungeon.level.heroFOV[ch.summoningPos]
		if self.visible or self.summoningParticles.visible then
			J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP, 1, f32(0.8))
		end
	end
end

function SpectralNecromancerSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)
	if anim == self._zap then
		local ch = self.ch
		if Class.isA(ch, J.Necromancer) then
			if ch.summoning then
				self:charge()
			else
				ch:onZapComplete()
				self:idle()
			end
		else
			self:idle()
		end
	end
end

return SpectralNecromancerSprite
