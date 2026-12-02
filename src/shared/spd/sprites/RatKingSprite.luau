-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/RatKingSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local RatKingSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.RatKingSprite", MobSprite)

local Animation = J.MovieClip.Animation

function RatKingSprite:init()
	MobSprite.init(self)
	self.festive = false

	self:resetAnims()
end

function RatKingSprite:resetAnims()
	local height = 16
	local c
	local Holiday = J.Holiday
	local holiday = Holiday.getCurrentHoliday()
	if holiday == Holiday.APRIL_FOOLS then
		height = 17
		c = 16
	elseif holiday == Holiday.WINTER_HOLIDAYS then
		height = 17
		c = 24
	else
		c = 0
	end

	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Class.isA(Dungeon.hero.armorAbility, J.Ratmogrify) then
		c = 8
		if self.parent ~= nil then
			self:aura(0xFFFF00, 5)
		end
	end

	self:texture(J.Assets.Sprites.RATKING)

	local frames = Class.make(J.TextureFilm, self._texture, 16, height)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, c + 0, c + 0, c + 0, c + 1)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, c + 2, c + 3, c + 4, c + 5, c + 6)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, c + 0)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, c + 0)

	self:play(self._idle)
end

function RatKingSprite:link(ch: any)
	MobSprite.link(self, ch)
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Class.isA(Dungeon.hero.armorAbility, J.Ratmogrify) then
		self:aura(0xFFFF00, 5)
	end
end

return RatKingSprite
