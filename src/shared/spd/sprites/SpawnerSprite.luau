-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SpawnerSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Float.isNaN(baseY) is `baseY ~= baseY`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local SpawnerSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SpawnerSprite", MobSprite)

local Animation = J.MovieClip.Animation

function SpawnerSprite:init()
	MobSprite.init(self)

	self.baseY = 0 / 0 -- Float.NaN

	self:texture(J.Assets.Sprites.SPAWNER)

	self.perspectiveRaise = f32(8 / 16)
	self.shadowOffset = f32(1.25)
	self.shadowHeight = f32(0.4)
	self.shadowWidth = 1

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self._idle = Class.make(Animation, 8, true)
	self._idle:frames(frames, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15)

	self.run = self._idle:clone()

	self._attack = self._idle:clone()

	self._die = self._idle:clone()

	self:play(self._idle)
end

function SpawnerSprite:place(cell: number)
	MobSprite.place(self, cell)
	self.baseY = self.y
end

function SpawnerSprite:update()
	MobSprite.update(self)
	if not self.paused then
		if self.baseY ~= self.baseY then
			self.baseY = self.y
		end
		local s = f32(math.sin(J.Game.timeTotal) / 3)
		self.y = f32(self.baseY + s)
		self.shadowOffset = f32(f32(1.25) - f32(f32(0.6) * s))
	end
end

function SpawnerSprite:die()
	J.Splash.around(self, self:blood(), 100)
	self:killAndErase()
end

function SpawnerSprite:bloodBurstA(from: any, damage: number)
	if self.alive then
		MobSprite.bloodBurstA(self, from, damage)
	end
end

return SpawnerSprite
