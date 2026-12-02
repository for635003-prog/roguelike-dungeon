-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/DM300Sprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The fields `charge` and `slam` share their names with the methods charge() and slam(int), so they
-- are `_charge` and `_slam` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local DM300Sprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DM300Sprite", MobSprite)

local Animation = J.MovieClip.Animation

function DM300Sprite:init()
	MobSprite.init(self)

	self._charge = nil
	self._slam = nil

	self.superchargeSparks = nil

	self:texture(J.Assets.Sprites.DM300)

	self:updateChargeState(false)
end

function DM300Sprite:updateChargeState(enraged: boolean)
	if self.superchargeSparks ~= nil then
		self.superchargeSparks.on = enraged
	end

	local c = if enraged then 10 else 0

	local frames = Class.make(J.TextureFilm, self._texture, 25, 22)

	self._idle = Class.make(Animation, if enraged then 15 else 10, true)
	self._idle:frames(frames, c + 0, c + 1)

	self.run = Class.make(Animation, if enraged then 15 else 10, true)
	self.run:frames(frames, c + 0, c + 2)

	self._attack = Class.make(Animation, 15, false)
	self._attack:frames(frames, c + 3, c + 4, c + 5)

	--unaffected by enrage state

	if self._charge == nil then
		self._charge = Class.make(Animation, 4, true)
		self._charge:frames(frames, 0, 10)

		self._slam = self._attack:clone()

		self._zap = Class.make(Animation, 15, false)
		self._zap:frames(frames, 6, 7, 7, 6)

		self._die = Class.make(Animation, 20, false)
		self._die:frames(frames, 0, 10, 0, 10, 0, 10, 0, 10, 0, 10, 0, 10, 0, 10, 0, 10, 0, 10, 0, 10)
	end

	if self.curAnim ~= self._charge then
		self:play(self._idle)
	end
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function DM300Sprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	J.MagicMissile.boltFromChar(self.parent, J.MagicMissile.SPECK + J.Speck.TOXIC, self, cell, function()
		self.ch:onZapComplete()
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)
end

function DM300Sprite:charge()
	self:play(self._charge)
end

function DM300Sprite:slam(cell: number)
	self:turnTo(self.ch.pos, cell)
	self:play(self._slam)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)
	J.PixelScene.shake(3, f32(0.7))
end

function DM300Sprite:onComplete(anim: any)
	if anim == self._zap or anim == self._slam then
		self:idle()
	end

	if anim == self._slam then
		self.ch:onSlamComplete()
	end

	MobSprite.onComplete(self, anim)

	if anim == self._die then
		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
		self:emitter():burst(J.BlastParticle.FACTORY, 100)
		self:killAndErase()
	end
end

function DM300Sprite:place(cell: number)
	if self.parent ~= nil then
		self.parent:bringToFront(self)
	end
	MobSprite.place(self, cell)
end

function DM300Sprite:link(ch: any)
	MobSprite.link(self, ch)

	self.superchargeSparks = self:emitter()
	self.superchargeSparks.autoKill = false
	self.superchargeSparks:pour(J.SparkParticle.STATIC, f32(0.05))
	self.superchargeSparks.on = false

	if Class.isA(ch, J.DM300) and ch:isSupercharged() then
		self:updateChargeState(true)
	end
end

function DM300Sprite:update()
	MobSprite.update(self)

	if self.superchargeSparks ~= nil then
		self.superchargeSparks.visible = self.visible
	end
end

function DM300Sprite:die()
	MobSprite.die(self)
	if self.superchargeSparks ~= nil then
		self.superchargeSparks.on = false
	end
end

function DM300Sprite:kill()
	MobSprite.kill(self)
	if self.superchargeSparks ~= nil then
		self.superchargeSparks:killAndErase()
	end
end

function DM300Sprite:blood(): number
	return 0xFFFFFF88
end

return DM300Sprite
