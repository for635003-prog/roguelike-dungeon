-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/DM100Sprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local DM100Sprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DM100Sprite", MobSprite)

local Animation = J.MovieClip.Animation

function DM100Sprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.DM100)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 14)

	local c = self:texOffset()

	self._idle = Class.make(Animation, 1, true)
	self._idle:frames(frames, 0 + c, 1 + c)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 6 + c, 7 + c, 8 + c, 9 + c)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, 2 + c, 3 + c, 4 + c, 0 + c)

	self._zap = Class.make(Animation, 8, false)
	self._zap:frames(frames, 5 + c, 5 + c, 1 + c)

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, 10 + c, 11 + c, 12 + c, 13 + c, 14 + c, 15 + c)

	self:play(self._idle)
end

function DM100Sprite:blood(): number
	return 0xFFFFFF88
end

function DM100Sprite:texOffset(): number
	return 0
end

-- zap(int pos); zap(pos, callback) is CharSprite's
function DM100Sprite:zap(pos: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, pos, ...)
		return
	end
	local enemy = J.Actor.findChar(pos)

	--shoot lightning from eye, not sprite center.
	local origin = self:center()
	if self.flipHorizontal then
		origin.y = f32(origin.y - f32(6 * self.scale.y))
		origin.x = f32(origin.x - f32(1 * self.scale.x))
	else
		origin.y = f32(origin.y - f32(8 * self.scale.y))
		origin.x = f32(origin.x + f32(1 * self.scale.x))
	end
	if enemy ~= nil then
		self.parent:add(Class.make(J.Lightning, origin, enemy.sprite:destinationCenter(), function()
			self.ch:next()
		end))
	else
		self.parent:add(Class.make(J.Lightning, origin, pos, function()
			self.ch:next()
		end))
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)

	MobSprite.zap(self, self.ch.pos)
	self:flash()
end

function DM100Sprite:die()
	local Speck = J.Speck
	self:emitter():burst(Speck.factory(Speck.WOOL), 5)
	MobSprite.die(self)
end

function DM100Sprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

-- ---------- DM100Sprite.Vault ----------

local Vault = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DM100Sprite$Vault", DM100Sprite)
DM100Sprite.Vault = Vault

function Vault:texOffset(): number
	return 16
end

return DM100Sprite
