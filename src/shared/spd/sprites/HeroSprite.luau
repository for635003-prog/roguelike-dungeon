-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/HeroSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `read` shares its name with read(), so it is `_read` (docs/PORTING.md section 9); the
-- animations CharSprite names with an underscore are its fields. avatar(Hero) and
-- avatar(HeroClass, int) are one function, told apart by the number of arguments.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local CharSprite = J.CharSprite
local HeroSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.HeroSprite", CharSprite)

local Animation = J.MovieClip.Animation

local FRAME_WIDTH = 12
local FRAME_HEIGHT = 15

local RUN_FRAMERATE = 20

local tiers: any = nil

function HeroSprite:init()
	CharSprite.init(self)
	self.fly = nil
	self._read = nil

	local Dungeon = J.Dungeon
	self:texture(Dungeon.hero.heroClass:spritesheet())
	self:updateArmor()

	self:link(Dungeon.hero)

	if self.ch:isAlive() then
		self:idle()
	else
		self:die()
	end
end

function HeroSprite:disguise(cls: any)
	self:texture(cls:spritesheet())
	self:updateArmor()
end

function HeroSprite:updateArmor()
	local Dungeon = J.Dungeon
	local film = Class.make(J.TextureFilm, HeroSprite.tiers(), Dungeon.hero:tier(), FRAME_WIDTH, FRAME_HEIGHT)

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(film, 0, 0, 0, 1, 0, 0, 1, 1)

	self.run = Class.make(Animation, RUN_FRAMERATE, true)
	self.run:frames(film, 2, 3, 4, 5, 6, 7)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(film, 8, 9, 10, 11, 12, 11)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(film, 13, 14, 15, 0)

	self._zap = self._attack:clone()

	self._operate = Class.make(Animation, 8, false)
	self._operate:frames(film, 16, 17, 16, 17)

	self.fly = Class.make(Animation, 1, true)
	self.fly:frames(film, 18)

	self._read = Class.make(Animation, 20, false)
	self._read:frames(film, 19, 20, 20, 20, 20, 20, 20, 20, 20, 19)

	if Dungeon.hero:isAlive() then
		self:idle()
	else
		self:die()
	end
end

function HeroSprite:place(p: number)
	CharSprite.place(self, p)
	if Class.isA(J.Game.scene(), J.GameScene) then
		J.Camera.main:panFollow(self, 5)
	end
end

function HeroSprite:move(from: number, to: number)
	CharSprite.move(self, from, to)
	if self.ch ~= nil and self.ch.flying then
		self:play(self.fly)
	end
	J.Camera.main:panFollow(self, 20)
end

function HeroSprite:idle()
	CharSprite.idle(self)
	if self.ch ~= nil and self.ch.flying then
		self:play(self.fly)
	end
end

-- jump(from, to, height, duration, callback); jump(from, to, callback) is CharSprite's, which
-- calls this one
function HeroSprite:jump(from: number, to: number, a: any, duration: number?, callback: any?)
	if duration == nil then
		CharSprite.jump(self, from, to, a)
		return
	end
	CharSprite.jump(self, from, to, a, duration, callback)
	self:play(self.fly)
	J.Camera.main:panFollow(self, 20)
end

function HeroSprite:read()
	self.animCallback = function()
		self:idle()
		self.ch:onOperateComplete()
	end
	self:play(self._read)
end

function HeroSprite:bloodBurstA(_from: any, _damage: number)
	--Does nothing.

	--[[
	 * This is both for visual clarity, and also for content ratings regarding violence
	 * towards human characters. The heroes are the only human or human-like characters which
	 * participate in combat, so removing all blood associated with them is a simple way to
	 * reduce the violence rating of the game.
	 ]]
end

function HeroSprite:update()
	self.sleeping = self.ch:isAlive() and self.ch.resting
	CharSprite.update(self)
end

function HeroSprite:sprint(speed: number)
	self.run.delay = f32(f32(1 / speed) / RUN_FRAMERATE)
end

function HeroSprite.tiers(): any
	if tiers == nil then
		local texture = J.TextureCache.get(J.Assets.Sprites.ROGUE)
		tiers = Class.make(J.TextureFilm, texture, texture.width, FRAME_HEIGHT)
	end
	return tiers
end

-- avatar(Hero hero) and avatar(HeroClass cl, int armorTier)
function HeroSprite.avatar(a: any, armorTier: number?): any
	if armorTier == nil then
		local hero = a
		local HeroDisguise = J.HeroDisguise
		if hero:buff(HeroDisguise) ~= nil then
			return HeroSprite.avatar(hero:buff(HeroDisguise):getDisguise(), hero:tier())
		else
			return HeroSprite.avatar(hero.heroClass, hero:tier())
		end
	end
	local cl = a
	local patch = HeroSprite.tiers():get(armorTier)
	local avatar = Class.make(J.Image, cl:spritesheet())
	local frame = avatar._texture:uvRect(1, 0, FRAME_WIDTH, FRAME_HEIGHT)
	frame:shift(patch.left, patch.top)
	avatar:frame(frame)
	return avatar
end

return HeroSprite
