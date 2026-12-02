-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Fireball.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The title scene's torch. new Fireball() and new Fireball(boolean second) are one init(second?):
-- with no argument the static `second` is taken and flipped, as the no-argument constructor does.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MovieClip = J.MovieClip
local Fireball = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Fireball", MovieClip)

local secondNext = false

function Fireball:init(second: boolean?)
	if second == nil then
		second = secondNext
		secondNext = not secondNext
	end
	MovieClip.init(self)

	local TextureFilm, Animation = J.TextureFilm, MovieClip.Animation
	local frames, anim
	if J.PixelScene.landscape() then
		self:texture("effects/fireball-tall.png")
		frames = Class.make(TextureFilm, self._texture, 61, 61)
	else
		self:texture("effects/fireball-short.png")
		frames = Class.make(TextureFilm, self._texture, 47, 47)
	end
	anim = Class.make(Animation, 24, true)
	anim:frames(frames, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23)
	self:play(anim)

	-- second fireball is flipped and has its animation offset
	if second then
		self.flipHorizontal = true
		self.curFrame = 12
		self:frame(self.curAnim._frames[self.curFrame])
	end
end

return Fireball
