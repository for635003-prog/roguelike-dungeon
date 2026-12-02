-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/ShamanSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested Red, Blue, Purple and Vault differ only in their bolt (set by an instance initializer,
-- after ShamanSprite's constructor) and texture offset, so one local function makes the four.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local MobSprite = J.MobSprite
local ShamanSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ShamanSprite", MobSprite)

local Animation = J.MovieClip.Animation

function ShamanSprite:init()
	MobSprite.init(self)

	self.boltType = 0

	local c = self:texOffset()

	self:texture(J.Assets.Sprites.SHAMAN)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 15)

	self._idle = Class.make(Animation, 2, true)
	self._idle:frames(frames, c + 0, c + 0, c + 0, c + 1, c + 0, c + 0, c + 1, c + 1)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, c + 4, c + 5, c + 6, c + 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, c + 2, c + 3, c + 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, c + 8, c + 9, c + 10)

	self:play(self._idle)
end

-- abstract
function ShamanSprite:texOffset(): number
	error("ShamanSprite.texOffset is abstract", 2)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function ShamanSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	J.MagicMissile.boltFromChar(self.parent, self.boltType, self, cell, function()
		self.ch:onZapComplete()
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function ShamanSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

-- ---------- ShamanSprite.Red, Blue, Purple, Vault ----------

local function variant(name: string, bolt: string, offset: number): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.ShamanSprite$" .. name, ShamanSprite)
	function cls:init()
		ShamanSprite.init(self)
		self.boltType = J.MagicMissile[bolt]
	end
	function cls:texOffset(): number
		return offset
	end
	ShamanSprite[name] = cls
	return cls
end

variant("Red", "SHAMAN_RED", 0)
variant("Blue", "SHAMAN_BLUE", 21)
variant("Purple", "SHAMAN_PURPLE", 42)
variant("Vault", "SHAMAN_ELMO", 63)

return ShamanSprite
