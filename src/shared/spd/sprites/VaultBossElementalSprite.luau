-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/VaultBossElementalSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The form is VaultBossElemental.ElementalForm; the switches compare the constants' names. The
-- private methods updateAnimations, createEmitter and createDoorEmitters are module locals.
-- ((RegularLevel) Dungeon.level).room(pos) calls the level room(), as the cast does.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local VaultBossElementalSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.VaultBossElementalSprite", MobSprite)

local Animation = J.MovieClip.Animation

-- VaultBossElemental.ElementalForm.values()
local function formValues(): any
	return J.VaultBossElemental.ElementalForm.values()
end

-- form.ordinal() and form.name()
local function ordinalOf(form: any): number
	return form:ordinal()
end
local function nameOf(form: any): string
	return form:name()
end

-- ((VaultBossElemental) ch).curForm(), when ch is one
local function curFormOf(ch: any): any
	if Class.isA(ch, J.VaultBossElemental) then
		return ch:curForm()
	end
	return nil
end

local updateAnimations: (self: any) -> ()
local createEmitter: (self: any) -> any
local createDoorEmitters: (self: any) -> any

function VaultBossElementalSprite:init()
	MobSprite.init(self)

	self.particles = nil
	self.doorLockVfx = nil

	self.perspectiveRaise = f32(2 / 16) --It's already huge and floats, so tiny raise

	self.form = nil

	self:texture(J.Assets.Sprites.VAULT_BOSS_ELEMENTAL)

	updateAnimations(self)
end

function VaultBossElementalSprite:setForm(form: any)
	self.form = form
	updateAnimations(self)
end

function VaultBossElementalSprite:linkVisuals(ch: any)
	MobSprite.linkVisuals(self, ch)
	if curFormOf(ch) ~= nil then
		self.form = curFormOf(ch)
	end
	updateAnimations(self)
end

function VaultBossElementalSprite:updateForm()
	if curFormOf(self.ch) ~= nil then
		self.form = curFormOf(self.ch)
	end
	updateAnimations(self)
end

-- private
function updateAnimations(self: any)
	--pick a random form if we have none
	if self.form == nil then
		self.form = formValues()[J.Random.Int(3)]
	end

	local c = 16 * ordinalOf(self.form)

	local frames = Class.make(J.TextureFilm, self._texture, 31, 30)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, c + 0, c + 1, c + 2, c + 3)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, c + 0, c + 1, c + 2, c + 3)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, c + 4, c + 5, c + 6)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 15, false)
	self._die:frames(frames, c + 7, c + 8, c + 9, c + 10, c + 11, c + 12, c + 13, c + 12)

	self._operate = self._attack:clone()

	self:play(self._idle)

	if self.particles ~= nil then
		self.particles:killAndErase()
		self.particles = createEmitter(self)
	end

	if self.doorLockVfx ~= nil then
		self.doorLockVfx[0]:killAndErase()
		self.doorLockVfx[1]:killAndErase()
		self.doorLockVfx = createDoorEmitters(self)
	end
end

function VaultBossElementalSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

-- zap(int cell); zap(cell, callback) is CharSprite's
function VaultBossElementalSprite:zap(cell: number, ...: any)
	if select("#", ...) > 0 then
		MobSprite.zap(self, cell, ...)
		return
	end
	self:zap(cell, nil)
	local Sample = J.Sample
	local form = nameOf(self.form)
	if form == "FROST" then
		self.ch:onZapComplete()
		Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	elseif form == "SHOCK" then
		self:zap(cell, nil)
		local Ballistica = J.Ballistica
		local b = Class.make(Ballistica, self.ch.pos, cell, Ballistica.STOP_SOLID)
		cell = b.collisionPos
		self.ch:onZapComplete()
		self.parent:add(Class.make(J.Lightning, self:center(), cell, nil))
		Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	else -- FIRE, default
		local MagicMissile = J.MagicMissile
		MagicMissile.boltFromChar(self.parent, MagicMissile.FIRE, self, cell, function()
			self.ch:onZapComplete()
		end)
		Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
	end
end

-- private
function createEmitter(self: any): any
	local emitter = self:emitter()
	--centered on the core sprite region
	emitter:pos(self, 8, 8, 16, 16)
	emitter.fillTarget = false
	local form = nameOf(self.form)
	if form == "FROST" then
		emitter:pour(J.MagicMissile.MagicParticle.FACTORY, f32(0.03))
	elseif form == "SHOCK" then
		emitter:pour(J.SparkParticle.STATIC, f32(0.03))
	else -- FIRE, default
		emitter:pour(J.FlameParticle.FACTORY, f32(0.03))
	end
	return emitter
end

-- private
function createDoorEmitters(self: any): any
	local Dungeon = J.Dungeon
	local room = Dungeon.level:room(self.ch.pos)
	if Class.isA(room, J.VaultFinalRoom) then
		local CellEmitter = J.CellEmitter
		local emitters = J.JArray.new(2)
		emitters[0] = CellEmitter.get(Dungeon.level:pointToCell(room.entryDoor))
		emitters[1] = CellEmitter.get(Dungeon.level:pointToCell(room.lockedDoor))
		local form = nameOf(self.form)
		if form == "FROST" then
			emitters[0]:pour(J.MagicMissile.MagicParticle.FACTORY, f32(0.1))
			emitters[1]:pour(J.MagicMissile.MagicParticle.FACTORY, f32(0.1))
		elseif form == "SHOCK" then
			emitters[0]:pour(J.SparkParticle.STATIC, f32(0.1))
			emitters[1]:pour(J.SparkParticle.STATIC, f32(0.1))
		else -- FIRE, default
			emitters[0]:pour(J.FlameParticle.FACTORY, f32(0.1))
			emitters[1]:pour(J.FlameParticle.FACTORY, f32(0.1))
		end
		return emitters
	else
		return nil
	end
end

function VaultBossElementalSprite:link(ch: any)
	MobSprite.link(self, ch)
	if self.particles == nil then
		self.particles = createEmitter(self)
	end
	if self.doorLockVfx == nil then
		self.doorLockVfx = createDoorEmitters(self)
	end
end

function VaultBossElementalSprite:update()
	MobSprite.update(self)

	if self.particles ~= nil then
		self.particles.visible = self.visible
	end
end

function VaultBossElementalSprite:die()
	MobSprite.die(self)
	if self.particles ~= nil then
		self.particles.on = false
	end
	if self.doorLockVfx ~= nil then
		self.doorLockVfx[0].on = false
		self.doorLockVfx[1].on = false
	end
end

function VaultBossElementalSprite:kill()
	MobSprite.kill(self)
	if self.particles ~= nil then
		self.particles:killAndErase()
	end
	if self.doorLockVfx ~= nil then
		self.doorLockVfx[0]:killAndErase()
		self.doorLockVfx[1]:killAndErase()
	end
end

function VaultBossElementalSprite:blood(): number
	local form = nameOf(self.form)
	if form == "FROST" then
		return 0xFF8EE3FF
	elseif form == "SHOCK" then
		return 0xFFFFFF85
	else -- FIRE, default
		return 0xFFFFBB33
	end
end

return VaultBossElementalSprite
