-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/FetidRatSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local FetidRatSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.FetidRatSprite", MobSprite)

local Animation = J.MovieClip.Animation

function FetidRatSprite:init()
	MobSprite.init(self)
	self.cloud = nil

	self:texture(J.Assets.Sprites.RAT)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 15)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 32, 32, 32, 33)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, 38, 39, 40, 41, 42)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 34, 35, 36, 37, 32)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 43, 44, 45, 46)

	self:play(self._idle)
end

function FetidRatSprite:link(ch: any)
	MobSprite.link(self, ch)

	if self.cloud == nil then
		self.cloud = self:emitter()
		local Speck = J.Speck
		self.cloud:pour(Speck.factory(Speck.STENCH), J.Jm.f32(0.7))
	end
end

function FetidRatSprite:update()
	MobSprite.update(self)

	if self.cloud ~= nil then
		self.cloud.visible = self.visible
	end
end

function FetidRatSprite:kill()
	MobSprite.kill(self)

	if self.cloud ~= nil then
		self.cloud.on = false
	end
end

return FetidRatSprite
