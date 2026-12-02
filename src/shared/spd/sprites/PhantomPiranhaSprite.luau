-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/PhantomPiranhaSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local PhantomPiranhaSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.PhantomPiranhaSprite", MobSprite)

local Animation = J.MovieClip.Animation

function PhantomPiranhaSprite:init()
	MobSprite.init(self)
	self.sparkles = nil

	self.renderShadow = false
	self.perspectiveRaise = J.Jm.f32(0.2)

	self:texture(J.Assets.Sprites.PIRANHA)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	local c = 21

	self._idle = Class.make(Animation, 8, true)
	self._idle:frames(frames, c + 0, c + 1, c + 2, c + 1)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(frames, c + 0, c + 1, c + 2, c + 1)

	self._attack = Class.make(Animation, 20, false)
	self._attack:frames(frames, c + 3, c + 4, c + 5, c + 6, c + 7, c + 8, c + 9, c + 10, c + 11)

	self._die = Class.make(Animation, 4, false)
	self._die:frames(frames, c + 12, c + 13, c + 14)

	self:play(self._idle)
end

function PhantomPiranhaSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.renderShadow = false

	if self.sparkles == nil then
		self.sparkles = self:emitter()
		local Speck = J.Speck
		self.sparkles:pour(Speck.factory(Speck.LIGHT), J.Jm.f32(0.5))
	end
end

function PhantomPiranhaSprite:update()
	MobSprite.update(self)

	if self.sparkles ~= nil then
		self.sparkles.visible = self.visible
	end
end

function PhantomPiranhaSprite:die()
	MobSprite.die(self)

	if self.sparkles ~= nil then
		self.sparkles.on = false
	end
end

function PhantomPiranhaSprite:kill()
	MobSprite.kill(self)

	if self.sparkles ~= nil then
		self.sparkles.on = false
	end
end

function PhantomPiranhaSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)

	if anim == self._attack then
		J.GameScene.ripple(self.ch.pos)
	end
end

return PhantomPiranhaSprite
