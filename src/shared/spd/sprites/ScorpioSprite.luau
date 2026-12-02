-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ScorpioSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local ScorpioSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ScorpioSprite", MobSprite)

local Animation = J.MovieClip.Animation

function ScorpioSprite:init()
	MobSprite.init(self)

	self.cellToAttack = 0

	self:texture(J.Assets.Sprites.SCORPIO)

	local frames = Class.make(J.TextureFilm, self._texture, 17, 17)

	self._idle = Class.make(Animation, 12, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 1, 2, 1, 2)

	self.run = Class.make(Animation, 8, true)
	self.run:frames(frames, 5, 5, 6, 6)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, 0, 3, 4)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 0, 7, 8, 9, 10)

	self:play(self._idle)
end

function ScorpioSprite:blood(): number
	return 0xFF44FF22
end

-- attack(int cell); attack(cell, callback) is CharSprite's
function ScorpioSprite:attack(cell: number, ...: any)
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

function ScorpioSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()

		self.parent
			:recycle(J.MissileSprite)
			:reset(self, self.cellToAttack, Class.make(ScorpioSprite.ScorpioShot), function()
				self.ch:onAttackComplete()
			end)
	else
		MobSprite.onComplete(self, anim)
	end
end

-- ---------- ScorpioSprite.ScorpioShot (a non-static inner class) ----------

local Item = J.Item
local ScorpioShot = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ScorpioSprite$ScorpioShot", Item)
Class.inner(ScorpioShot)
ScorpioSprite.ScorpioShot = ScorpioShot

function ScorpioShot:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.FISHING_SPEAR
end

return ScorpioSprite
