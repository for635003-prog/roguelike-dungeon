-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/RotHeartSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local RotHeartSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.RotHeartSprite", MobSprite)

local Animation = J.MovieClip.Animation

function RotHeartSprite:init()
	MobSprite.init(self)

	self.cloud = nil

	self.perspectiveRaise = f32(0.2)

	self:texture(J.Assets.Sprites.ROT_HEART)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(frames, 0)

	self.run = Class.make(Animation, 1, true)
	self.run:frames(frames, 0)

	self._attack = Class.make(Animation, 1, false)
	self._attack:frames(frames, 0)

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, 1, 2, 3, 4, 5, 6, 7, 7, 7)

	self:play(self._idle)
end

function RotHeartSprite:blood(): number
	return 0xFF88CC44
end

function RotHeartSprite:link(ch: any)
	MobSprite.link(self, ch)

	self.renderShadow = false

	if self.cloud == nil then
		self.cloud = self:emitter()
		local Speck = J.Speck
		self.cloud:pour(Speck.factory(Speck.TOXIC), f32(0.7))
	end
end

function RotHeartSprite:turnTo(_from: number, _to: number)
	--do nothing
end

function RotHeartSprite:update()
	MobSprite.update(self)

	if self.cloud ~= nil then
		self.cloud.visible = self.visible
	end
end

function RotHeartSprite:die()
	MobSprite.die(self)

	if self.cloud ~= nil then
		self.cloud.on = false
	end
end

return RotHeartSprite
