-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SpinnerSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local SpinnerSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SpinnerSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SpinnerSprite:init()
	MobSprite.init(self)

	self.perspectiveRaise = 0

	self:texture(J.Assets.Sprites.SPINNER)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 1, 0, 1)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 0, 2, 0, 3)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 0, 4, 5, 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 6, 7, 8, 9)

	self:play(self._idle)
end

function SpinnerSprite:blood(): number
	return 0xFFBFE5B8
end

function SpinnerSprite:link(ch: any)
	MobSprite.link(self, ch)
	if self.parent ~= nil then
		self.parent:sendToBack(self)
		if self._aura ~= nil then
			self.parent:sendToBack(self._aura)
		end
	end
	self.renderShadow = false
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function SpinnerSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(self.parent, MagicMissile.MAGIC_MISSILE, self, cell, function()
		self.ch:shootWeb()
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.MISS)
end

function SpinnerSprite:onComplete(anim: any)
	if anim == self._zap then
		self:play(self.run)
	end
	MobSprite.onComplete(self, anim)
end

return SpinnerSprite
