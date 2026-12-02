-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/SentrySprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- zap(int pos) is overridden alone: zap(pos, callback) is CharSprite's.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
--a generic class for various different sentry NPCs
-- notably not the sentries from wand of warding though
local SentrySprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SentrySprite", MobSprite)

local Animation = J.MovieClip.Animation

-- `new Beam.DeathRay(from, to)`
local function deathRay(from: any, to: any): any
	return Class.make(J.Beam.DeathRay, from, to)
end

-- abstract
function SentrySprite:texOffset(): number
	error("SentrySprite.texOffset is abstract", 2)
end

function SentrySprite:init()
	MobSprite.init(self)
	self.charging = nil
	self.chargeParticles = nil
	self.baseY = 0 / 0

	self:texture(J.Assets.Sprites.SENTRY)

	self._idle = Class.make(Animation, 1, true)
	local ofs = self:texOffset()
	self._idle:frames(self._texture:uvRect(ofs * 8, 0, (ofs + 1) * 8, 15))

	self.run = self._idle:clone()
	self._attack = self._idle:clone()
	self.charging = self._idle:clone()
	self._die = self._idle:clone()
	self._zap = self._idle:clone()

	self:play(self._idle)
end

-- zap(int pos); zap(pos, callback) is CharSprite's
function SentrySprite:zap(pos: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, pos, ...)
		return
	end
	self:idle()
	self:flash()
	self:emitter():burst(J.MagicMissile.WardParticle.UP, 2)
	local Actor = J.Actor
	if Actor.findChar(pos) ~= nil then
		self.parent:add(deathRay(self:center(), Actor.findChar(pos).sprite:center()))
	else
		self.parent:add(deathRay(self:center(), J.CharSprite.raisedTileCenterToWorld(pos)))
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	self.ch:onZapComplete()
end

function SentrySprite:link(ch: any)
	MobSprite.link(self, ch)

	self.chargeParticles = self:centerEmitter()
	self.chargeParticles.autoKill = false
	self.chargeParticles:pour(J.MagicMissile.MagicParticle.ATTRACTING, f32(0.05))
	self.chargeParticles.on = self.curAnim == self.charging
end

function SentrySprite:die()
	MobSprite.die(self)
	if self.chargeParticles ~= nil then
		self.chargeParticles.on = false
	end
end

function SentrySprite:kill()
	MobSprite.kill(self)
	if self.chargeParticles ~= nil then
		self.chargeParticles:killAndErase()
	end
end

function SentrySprite:charge()
	self:play(self.charging)
	if self.visible and self.ch ~= nil then
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
	end
end

-- play(Animation anim); play(anim, force) is MovieClip's
function SentrySprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	if self.chargeParticles ~= nil then
		self.chargeParticles.on = anim == self.charging
	end
	MobSprite.play(self, anim)
end

function SentrySprite:place(cell: number)
	MobSprite.place(self, cell)
	self.baseY = self.y
end

function SentrySprite:turnTo(_from: number, _to: number)
	--do nothing
end

function SentrySprite:update()
	MobSprite.update(self)
	if self.chargeParticles ~= nil then
		self.chargeParticles:pos(self:center())
		self.chargeParticles.visible = self.visible
	end

	if not self.paused then
		if self.baseY ~= self.baseY then
			self.baseY = self.y
		end
		local timeTotal = J.Game.timeTotal
		self.y = f32(self.baseY + f32(math.sin(timeTotal)))
		self.shadowOffset = f32(f32(0.25) - f32(f32(0.8) * f32(math.sin(timeTotal))))
	end
end

-- ---------- the sentries ----------

local Red = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SentrySprite$Red", SentrySprite)
SentrySprite.Red = Red

function Red:texOffset(): number
	return 0
end

local VaultScan = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SentrySprite$VaultScan", SentrySprite)
SentrySprite.VaultScan = VaultScan

function VaultScan:texOffset(): number
	return 1
end

local VaultLaser = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.SentrySprite$VaultLaser", SentrySprite)
SentrySprite.VaultLaser = VaultLaser

function VaultLaser:texOffset(): number
	return 2
end

return SentrySprite
