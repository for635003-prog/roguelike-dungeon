-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ShopkeeperSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local ShopkeeperSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ShopkeeperSprite", MobSprite)

local Animation = J.MovieClip.Animation

function ShopkeeperSprite:init()
	MobSprite.init(self)
	self.coin = nil

	self:texture(J.Assets.Sprites.KEEPER)
	local film = Class.make(J.TextureFilm, self._texture, 14, 14)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(film, 1, 1, 1, 1, 1, 0, 0, 0, 0)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(film, 0)

	self.run = self._idle:clone()

	self._attack = self._idle:clone()

	self:idle()
end

function ShopkeeperSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)

	if self.visible and anim == self._idle then
		if self.coin == nil then
			self.coin = Class.make(J.PixelParticle)
			self.parent:add(self.coin)
		end
		self.coin:reset(
			J.Jm.f32(self.x + (if self.flipHorizontal then 0 else 13)),
			J.Jm.f32(self.y + 7),
			0xFFFF00,
			1,
			J.Jm.f32(0.5)
		)
		self.coin.speed.y = -40
		self.coin.acc.y = 160
	end
end

return ShopkeeperSprite
