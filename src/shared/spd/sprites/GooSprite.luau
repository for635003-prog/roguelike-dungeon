-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GooSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The fields `pumpAttack` and `spray` share their names with methods, so they are `_pumpAttack`
-- and `_spray` (docs/PORTING.md section 9). GooParticle.FACTORY is an Emitter.Factory with emit
-- set on it (section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MobSprite = J.MobSprite
local GooSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GooSprite", MobSprite)

local Animation = J.MovieClip.Animation

function GooSprite:init()
	MobSprite.init(self)

	self.pump = nil
	self._pumpAttack = nil

	self._spray = nil

	self.pumpUpEmitterDist = 0
	self.lastPumpUpPos = -1
	self.pumpUpEmitters = Class.make(J.ArrayList)

	self:texture(J.Assets.Sprites.GOO)

	local frames = Class.make(J.TextureFilm, self._texture, 20, 14)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, 2, 1, 0, 0, 1)

	self.run = Class.make(Animation, 15, true)
	self.run:frames(frames, 3, 2, 1, 2)

	self.pump = Class.make(Animation, 20, true)
	self.pump:frames(frames, 4, 3, 2, 1, 0)

	self._pumpAttack = Class.make(Animation, 20, false)
	self._pumpAttack:frames(frames, 4, 3, 2, 1, 0, 7)

	self._attack = Class.make(Animation, 10, false)
	self._attack:frames(frames, 8, 9, 10)

	self._die = Class.make(Animation, 10, false)
	self._die:frames(frames, 5, 6, 7)

	self:play(self._idle)

	self._spray = self:centerEmitter()
	if self._spray ~= nil then
		self._spray.autoKill = false
		self._spray:pour(GooSprite.GooParticle.FACTORY, f32(0.04))
		self._spray.on = false
	end
end

function GooSprite:link(ch: any)
	MobSprite.link(self, ch)
	if ch.HP * 2 <= ch.HT then
		self:spray(true)
	end
end

function GooSprite:pumpUp(warnDist: number)
	self.pumpUpEmitterDist = warnDist
	if warnDist > 0 then
		self:play(self.pump)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP, 1, if warnDist == 1 then f32(0.8) else 1)
	end
	self:updateEmitters()
end

function GooSprite:updateEmitters()
	self:clearEmitters()
	local ch = self.ch
	if self.pumpUpEmitterDist > 0 and ch ~= nil then
		self.lastPumpUpPos = ch.pos
		local Dungeon = J.Dungeon
		if ch.fieldOfView == nil or ch.fieldOfView.length ~= Dungeon.level:length() then
			ch.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
			Dungeon.level:updateFieldOfView(ch, ch.fieldOfView)
		end
		local Ballistica = J.Ballistica
		local params = bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID, Ballistica.IGNORE_SOFT_SOLID)
		for i = 0, Dungeon.level:length() - 1 do
			if
				ch.fieldOfView ~= nil
				and ch.fieldOfView[i]
				and Dungeon.level:distance(i, ch.pos) <= self.pumpUpEmitterDist
				and Class.make(Ballistica, ch.pos, i, params).collisionPos == i
				and Class.make(Ballistica, i, ch.pos, params).collisionPos == ch.pos
			then
				local e = J.CellEmitter.get(i)
				e:pour(GooSprite.GooParticle.FACTORY, f32(0.04))
				self.pumpUpEmitters:add(e)
			end
		end
	end
end

function GooSprite:clearEmitters()
	for _, e in self.pumpUpEmitters do
		e.on = false
	end
	self.pumpUpEmitters:clear()
end

function GooSprite:triggerEmitters()
	for _, e in self.pumpUpEmitters do
		e:burst(J.ElmoParticle.FACTORY, 10)
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	self.pumpUpEmitterDist = 0
	self.pumpUpEmitters:clear()
end

function GooSprite:pumpAttack()
	self:play(self._pumpAttack)
end

-- play(Animation anim); play(anim, force) is MovieClip's
function GooSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	if anim ~= self.pump and anim ~= self._pumpAttack then
		self.pumpUpEmitterDist = 0
		self:clearEmitters()
	end
	MobSprite.play(self, anim)
end

function GooSprite:blood(): number
	return 0xFF000000
end

function GooSprite:spray(on: boolean)
	self._spray.on = on
end

function GooSprite:update()
	MobSprite.update(self)
	if self._spray ~= nil then
		self._spray:pos(self:center())
		self._spray.visible = self.visible
	end
	if self.pumpUpEmitterDist > 0 and self.ch ~= nil and self.ch.pos ~= self.lastPumpUpPos then
		self:updateEmitters()
	end
end

-- ---------- GooSprite.GooParticle ----------

local Shrinking = J.PixelParticle.Shrinking
local GooParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GooSprite$GooParticle", Shrinking)
GooSprite.GooParticle = GooParticle

GooParticle.FACTORY = Class.make(J.Emitter.Factory)
function GooParticle.FACTORY:emit(emitter: any, _index: number, x: number, y: number)
	emitter:recycle(GooParticle):reset(x, y)
end

function GooParticle:init()
	Shrinking.init(self)

	self:color(0x000000)
	self.lifespan = f32(0.3)

	self.acc:set(0, 50)
end

-- reset(float x, float y)
function GooParticle:reset(x: number, y: number)
	self:revive()

	self.x = f32(x)
	self.y = f32(y)

	self.left = self.lifespan

	self._size = 4
	local Random = J.Random
	self.speed:polar(-Random.Float(J.PointF.PI), Random.Float(32, 48))
end

function GooParticle:update()
	Shrinking.update(self)
	local p = f32(self.left / self.lifespan)
	self.am = if p > 0.5 then f32(f32(1 - p) * 2) else 1
end

function GooSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)

	if anim == self._pumpAttack then
		self:triggerEmitters()

		self:idle()
		self.ch:onAttackComplete()
	elseif anim == self._die then
		self._spray:killAndErase()
	end
end

return GooSprite
