-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MimicSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local MimicSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MimicSprite", MobSprite)

local Animation = J.MovieClip.Animation

function MimicSprite:texOffset(): number
	return 0
end

function MimicSprite:init()
	MobSprite.init(self)

	self.advancedHiding = nil
	self.hiding = nil

	--adjust shadow slightly to account for 1 empty bottom pixel (used for border while hiding)
	self.perspectiveRaise = f32(5 / 16) --5 pixels
	self.shadowWidth = 1
	self.shadowOffset = f32(-0.4)

	local c = self:texOffset()

	self:texture(J.Assets.Sprites.MIMIC)

	local frames = Class.make(J.TextureFilm, self._texture, 16, 16)

	self.advancedHiding = Class.make(Animation, 1, true)
	self.advancedHiding:frames(frames, 0 + c)

	self.hiding = Class.make(Animation, 1, true)
	self.hiding:frames(frames, 1 + c, 1 + c, 1 + c, 1 + c, 1 + c, 2 + c)

	self._idle = Class.make(Animation, 5, true)
	self._idle:frames(frames, 3 + c, 3 + c, 3 + c, 4 + c, 4 + c)

	self.run = Class.make(Animation, 10, true)
	self.run:frames(frames, 3 + c, 4 + c, 5 + c, 6 + c, 6 + c, 5 + c, 4 + c)

	self._attack = Class.make(Animation, 10, false)
	self._attack:frames(frames, 3 + c, 7 + c, 8 + c, 9 + c)

	self._die = Class.make(Animation, 5, false)
	self._die:frames(frames, 10 + c, 11 + c, 12 + c)

	self:play(self._idle)
end

function MimicSprite:linkVisuals(ch: any)
	MobSprite.linkVisuals(self, ch)
	if ch.alignment == J.Char.Alignment.NEUTRAL then
		self:hideMimic(ch)
	end
end

function MimicSprite:hideMimic(ch: any)
	if Class.isA(ch, J.Mimic) and ch:stealthy() then
		self:play(self.advancedHiding)
		self.visibleOutOfFFOV = true
	else
		self:play(self.hiding)
		self.visibleOutOfFFOV = false
	end
	self:hideSleep()
end

-- play(Animation anim); play(anim, force) is MovieClip's
function MimicSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	MobSprite.play(self, anim)
	if anim ~= self.advancedHiding then
		self.visibleOutOfFFOV = false
	end
end

function MimicSprite:showSleep()
	if self.curAnim == self.hiding or self.curAnim == self.advancedHiding then
		return
	end
	MobSprite.showSleep(self)
end

-- ---------- MimicSprite.Golden ----------

local Golden = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MimicSprite$Golden", MimicSprite)
MimicSprite.Golden = Golden

function Golden:texOffset(): number
	return 16
end

-- ---------- MimicSprite.Crystal ----------

local Crystal = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MimicSprite$Crystal", MimicSprite)
MimicSprite.Crystal = Crystal

function Crystal:texOffset(): number
	return 32
end

-- ---------- MimicSprite.Ebony ----------

local Ebony = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MimicSprite$Ebony", MimicSprite)
MimicSprite.Ebony = Ebony

function Ebony:texOffset(): number
	return 48
end

function Ebony:hideMimic(ch: any)
	MimicSprite.hideMimic(self, ch)
	self:alpha(f32(0.2))
end

function Ebony:resetColor()
	MimicSprite.resetColor(self)
	if self.advancedHiding ~= nil and self.curAnim == self.advancedHiding then
		self:alpha(f32(0.2))
	end
end

-- play(Animation anim); play(anim, force) is MovieClip's
function Ebony:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MimicSprite.play(self, anim, ...)
		return
	end
	if self.curAnim == self.advancedHiding and anim ~= self.advancedHiding then
		self:alpha(1)
	end
	MimicSprite.play(self, anim)
end

return MimicSprite
