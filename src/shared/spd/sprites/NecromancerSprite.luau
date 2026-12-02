-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/NecromancerSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local NecromancerSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.NecromancerSprite", MobSprite)

local Animation = J.MovieClip.Animation

function NecromancerSprite:init()
	MobSprite.init(self)

	self.charging = nil
	self.summoningBones = nil

	self:texture(J.Assets.Sprites.NECRO)
	local film = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, 0, 0, 0, 1, 0, 0, 0, 0, 1)

	self.run = Class.make(Animation, 8, true)
	self.run:frames(film, 0, 0, 0, 2, 3, 4)

	self._zap = Class.make(Animation, 10, false)
	self._zap:frames(film, 5, 6, 7, 8)

	self.charging = Class.make(Animation, 5, true)
	self.charging:frames(film, 7, 8)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(film, 9, 10, 11, 12)

	self._attack = self._zap:clone()

	self:idle()
end

function NecromancerSprite:link(ch: any)
	MobSprite.link(self, ch)
	if Class.isA(ch, J.Necromancer) and ch.summoning then
		self:zap(ch.summoningPos)
	end
end

function NecromancerSprite:update()
	MobSprite.update(self)
	if self.summoningBones ~= nil and self.ch.summoningPos ~= -1 then
		self.summoningBones.visible = J.Dungeon.level.heroFOV[self.ch.summoningPos]
	end
end

function NecromancerSprite:die()
	MobSprite.die(self)
	if self.summoningBones ~= nil then
		self.summoningBones.on = false
	end
end

function NecromancerSprite:kill()
	MobSprite.kill(self)
	if self.summoningBones ~= nil then
		self.summoningBones.on = false
	end
end

function NecromancerSprite:cancelSummoning()
	if self.summoningBones ~= nil then
		self.summoningBones.on = false
	end
end

function NecromancerSprite:finishSummoning()
	if self.summoningBones ~= nil then
		if self.summoningBones.visible and self.summoningBones.on then
			J.Sample.INSTANCE:play(J.Assets.Sounds.BONES)
			local Speck = J.Speck
			self.summoningBones:burst(Speck.factory(Speck.RATTLE), 5)
		end
		self.summoningBones.on = false
	end
	self:idle()
end

function NecromancerSprite:charge()
	self:play(self.charging)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function NecromancerSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)
	local ch = self.ch
	if Class.isA(ch, J.Necromancer) and ch.summoning then
		if self.summoningBones ~= nil then
			self.summoningBones.on = false
		end
		self.summoningBones = J.CellEmitter.get(ch.summoningPos)
		local Speck = J.Speck
		self.summoningBones:pour(Speck.factory(Speck.RATTLE), f32(0.2))
		self.summoningBones.visible = J.Dungeon.level.heroFOV[ch.summoningPos]
		if self.visible or self.summoningBones.visible then
			J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP, 1, f32(0.8))
		end
	end
end

function NecromancerSprite:onComplete(anim: any)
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

return NecromancerSprite
