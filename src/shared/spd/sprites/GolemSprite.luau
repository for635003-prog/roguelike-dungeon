-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GolemSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `teleParticles` shares its name with the method teleParticles(boolean), so it is
-- `_teleParticles` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local GolemSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GolemSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GolemSprite:init()
	MobSprite.init(self)

	self._teleParticles = nil
	self.died = false

	self:texture(J.Assets.Sprites.GOLEM)

	local frames = Class.make(J.TextureFilm, self._texture, 17, 19)

	self._idle = Class.make(Animation, 4, true)
	self._idle:frames(frames, 0, 1)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, 2, 3, 4, 5)

	self._attack = Class.make(Animation, 10, false)
	self._attack:frames(frames, 6, 7, 8)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, 9, 10, 11, 12, 13)

	self:play(self._idle)
end

function GolemSprite:blood(): number
	return 0xFF80706c
end

function GolemSprite:link(ch: any)
	MobSprite.link(self, ch)

	self._teleParticles = self:emitter()
	self._teleParticles.autoKill = false
	self._teleParticles:pour(J.ElmoParticle.FACTORY, f32(0.05))
	self._teleParticles.on = false
end

function GolemSprite:update()
	MobSprite.update(self)
	if self._teleParticles ~= nil then
		self._teleParticles:pos(self)
		self._teleParticles.visible = self.visible
	end
end

function GolemSprite:kill()
	MobSprite.kill(self)

	if self._teleParticles ~= nil then
		self._teleParticles.on = false
	end
end

function GolemSprite:teleParticles(value: boolean)
	if self._teleParticles ~= nil then
		self._teleParticles.on = value
	end
end

-- play(Animation anim, boolean force). Java's play(anim) is CharSprite's, whose super.play(anim)
-- is MovieClip's play(anim, false), which this overrides: the one-argument form runs CharSprite's
-- check and then reaches the two-argument form.
function GolemSprite:play(anim: any, ...: any)
	if select("#", ...) == 0 then
		--Shouldn't interrupt the dying animation (CharSprite.play)
		if self.curAnim == nil or self.curAnim ~= self._die then
			self:play(anim, false)
		end
		return
	end
	if self._teleParticles ~= nil then
		self._teleParticles.on = false
	end
	MobSprite.play(self, anim, ...)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function GolemSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	MobSprite.zap(self, cell)

	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(self.parent, MagicMissile.ELMO, self, cell, function()
		if Class.isA(self.ch, J.Golem) then
			self.ch:onZapComplete()
		end
	end)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function GolemSprite:onComplete(anim: any)
	if anim == self._die and not self.died then
		self.died = true
		self:emitter():burst(J.ElmoParticle.FACTORY, 4)
	end
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

return GolemSprite
