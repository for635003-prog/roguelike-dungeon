-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/FungalSentrySprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local FungalSentrySprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.FungalSentrySprite", MobSprite)

local Animation = J.MovieClip.Animation

function FungalSentrySprite:init()
	MobSprite.init(self)

	self.cellToAttack = 0

	self:texture(J.Assets.Sprites.FUNGAL_SENTRY)

	local frames = Class.make(J.TextureFilm, self._texture, 18, 18)

	self._idle = Class.make(Animation, 0, true)
	self._idle:frames(frames, 0)

	self.run = Class.make(Animation, 0, true)
	self.run:frames(frames, 0)

	self._attack = Class.make(Animation, 24, false)
	self._attack:frames(frames, 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
end

function FungalSentrySprite:blood(): number
	return 0xFF88CC44
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function FungalSentrySprite:attack(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.attack(self, cell, ...)
		return
	end
	if not J.Dungeon.level:adjacent(cell, self.ch.pos) then
		self.cellToAttack = cell

		self:zap(cell)
	else
		MobSprite.attack(self, cell)
	end
end

function FungalSentrySprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()

		local MagicMissile = J.MagicMissile
		MagicMissile.boltFromChar(self.parent, MagicMissile.POISON, self, self.cellToAttack, function()
			self.ch:onAttackComplete()
		end)
	else
		MobSprite.onComplete(self, anim)
	end
end

function FungalSentrySprite:turnTo(_from: number, _to: number)
	--do nothing
end

return FungalSentrySprite
