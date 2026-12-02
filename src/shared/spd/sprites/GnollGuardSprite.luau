-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GnollGuardSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local GnollGuardSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GnollGuardSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GnollGuardSprite:init()
	MobSprite.init(self)

	self.earthArmor = nil

	self:texture(J.Assets.Sprites.GNOLL_GUARD)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 4, 5, 6, 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 2, 3, 0)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 8, 9, 10)

	self:play(self._idle)
end

function GnollGuardSprite:link(ch: any)
	MobSprite.link(self, ch)

	if Class.isA(ch, J.GnollGuard) and ch:hasSapper() then
		self:setupArmor()
	end
end

function GnollGuardSprite:setupArmor()
	if self.earthArmor == nil then
		self.earthArmor = self:emitter()
		self.earthArmor.fillTarget = false
		self.earthArmor.y = f32(self:height() / 2)
		self.earthArmor.x = f32(2 * self.scale.x)
		self.earthArmor.width = f32(self:width() - f32(4 * self.scale.x))
		self.earthArmor.height = f32(self:height() - f32(10 * self.scale.y))
		self.earthArmor:pour(J.EarthParticle.SMALL, f32(0.15))
	end
end

function GnollGuardSprite:loseArmor()
	if self.earthArmor ~= nil then
		self.earthArmor.on = false
		self.earthArmor = nil
	end
end

function GnollGuardSprite:update()
	MobSprite.update(self)

	if self.earthArmor ~= nil then
		self.earthArmor.visible = self.visible
	end
end

function GnollGuardSprite:die()
	MobSprite.die(self)
	if self.earthArmor ~= nil then
		self.earthArmor.on = false
		self.earthArmor = nil
	end
end

function GnollGuardSprite:kill()
	MobSprite.kill(self)
	if self.earthArmor ~= nil then
		self.earthArmor.on = false
		self.earthArmor = nil
	end
end

return GnollGuardSprite
