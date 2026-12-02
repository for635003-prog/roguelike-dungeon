-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/DM200Sprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local DM200Sprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DM200Sprite", MobSprite)

local Animation = J.MovieClip.Animation

function DM200Sprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.DM200)

	local frames = Class.make(J.TextureFilm, self._texture, 21, 18)

	local c = self:texOffset()

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, c + 0, c + 1)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, c + 2, c + 3)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, c + 4, c + 5, c + 6)

	self._zap = Class.make(Animation, 15, false)
	self._zap:frames(frames, c + 7, c + 8, c + 8, c + 7)

	self._die = Class.make(Animation, 8, false)
	self._die:frames(frames, c + 9, c + 10, c + 11)

	self:play(self._idle)
end

function DM200Sprite:blood(): number
	return 0xFFFFFF88
end

function DM200Sprite:texOffset(): number
	return 0
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function DM200Sprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	J.MagicMissile.boltFromChar(self.parent, J.MagicMissile.SPECK + J.Speck.TOXIC, self, cell, function()
		self.ch:onZapComplete()
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)
	J.GLog.w(J.Messages.get(J.DM200, "vent"))
end

function DM200Sprite:place(cell: number)
	if self.parent ~= nil then
		self.parent:bringToFront(self)
	end
	MobSprite.place(self, cell)
end

function DM200Sprite:die()
	local Speck = J.Speck
	self:emitter():burst(Speck.factory(Speck.WOOL), 8)
	MobSprite.die(self)
end

function DM200Sprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

-- ---------- DM200Sprite.Vault ----------

local Vault = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DM200Sprite$Vault", DM200Sprite)
DM200Sprite.Vault = Vault

function Vault:texOffset(): number
	return 24
end

return DM200Sprite
