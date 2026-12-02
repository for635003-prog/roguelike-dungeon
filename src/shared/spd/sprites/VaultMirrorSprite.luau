-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/VaultMirrorSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local VaultMirrorSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.VaultMirrorSprite", MobSprite)

local Animation = J.MovieClip.Animation

function VaultMirrorSprite:init()
	MobSprite.init(self)

	self.renderShadow = false
	self.visibleOutOfFFOV = true

	self:texture(J.Assets.Sprites.VAULT_MIRROR)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 23)

	self._idle = Class.make(Animation, 15, true)
	--4 seconds of nothing, then shine animation
	self._idle:frames(
		frames,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		1,
		2,
		3,
		4,
		5,
		6,
		7,
		8,
		9
	)

	self.run = self._idle:clone()

	self._attack = self._idle:clone()

	self._die = self._idle:clone()

	self:play(self._idle)
end

function VaultMirrorSprite:turnTo(_from: number, _to: number)
	self.flipHorizontal = false
end

function VaultMirrorSprite:link(ch: any)
	MobSprite.link(self, ch)
	self.renderShadow = false
end

return VaultMirrorSprite
