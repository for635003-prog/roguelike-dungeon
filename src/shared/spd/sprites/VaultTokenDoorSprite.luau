-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/VaultTokenDoorSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local VaultTokenDoorSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.VaultTokenDoorSprite", MobSprite)

local Animation = J.MovieClip.Animation

function VaultTokenDoorSprite:init()
	MobSprite.init(self)

	self.perspectiveRaise = f32(4 / 16) --2 pixels less, to align with door visuals
	self.renderShadow = false
	self.visibleOutOfFFOV = true

	self:texture(J.Assets.Sprites.VAULT_TOKENS_DOOR)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 1, false)
	self._idle:frames(frames, 0)

	self.run = self._idle:clone()

	self._attack = self._idle:clone()

	self._die = self._idle:clone()

	self:play(self._idle)
end

function VaultTokenDoorSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.renderShadow = false
end

return VaultTokenDoorSprite
