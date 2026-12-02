-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/GnollGeomancerSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local GnollGeomancerSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.GnollGeomancerSprite", MobSprite)

local Animation = J.MovieClip.Animation

local updateAnims: (self: any) -> ()

function GnollGeomancerSprite:init()
	MobSprite.init(self)

	self.isStatue = false

	self.earthArmor = nil

	self:texture(J.Assets.Sprites.GNOLL_GEOMANCER)

	updateAnims(self)

	self.scale:set(f32(1.25))
end

-- ch.buff(GnollGeomancer.RockArmor.class) != null
local function hasRockArmor(ch: any): boolean
	return ch:buff(J.GnollGeomancer.RockArmor) ~= nil
end

function GnollGeomancerSprite:link(ch: any)
	MobSprite.link(self, ch)

	if Class.isA(ch, J.GnollGeomancer) and ch:hasSapper() then
		self:setupArmor()
	end

	if ch ~= nil and (hasRockArmor(ch) ~= self.isStatue) then
		self.isStatue = not self.isStatue
		updateAnims(self)
	end
end

-- private
function updateAnims(self: any)
	local frames = Class.make(J.TextureFilm, self._texture, 12, 16)

	local ofs = if self.isStatue then 21 else 0
	self._idle = Class.make(Animation, if self.isStatue then 1 else 2, true)
	self._idle:frames(frames, ofs + 0, ofs + 0, ofs + 0, ofs + 1, ofs + 0, ofs + 0, ofs + 1, ofs + 1)

	self.run = Class.make(Animation, 12, true)
	self.run:frames(frames, ofs + 4, ofs + 5, ofs + 6, ofs + 7)

	self._attack = Class.make(Animation, 12, false)
	self._attack:frames(frames, ofs + 2, ofs + 3, ofs + 0)

	self._zap = self._attack:clone()

	self._die = Class.make(Animation, 12, false)
	self._die:frames(frames, ofs + 8, ofs + 9, ofs + 10)

	self:play(self._idle)
	self:play(self._idle)
end

function GnollGeomancerSprite:setupArmor()
	if self.earthArmor == nil then
		self.earthArmor = self:emitter()
		self.earthArmor.fillTarget = false
		self.earthArmor.y = f32(self:height() / 2)
		self.earthArmor.x = f32(2 * self.scale.x)
		self.earthArmor.width = f32(self:width() - f32(4 * self.scale.x))
		self.earthArmor.height = f32(self:height() - f32(10 * self.scale.y))
		self.earthArmor:pour(J.EarthParticle.SMALL, f32(0.15))
	end
end

function GnollGeomancerSprite:loseArmor()
	if self.earthArmor ~= nil then
		self.earthArmor.on = false
		self.earthArmor = nil
	end
end

function GnollGeomancerSprite:update()
	MobSprite.update(self)

	if self.earthArmor ~= nil then
		self.earthArmor.visible = self.visible
	end
end

function GnollGeomancerSprite:die()
	MobSprite.die(self)
	if self.earthArmor ~= nil then
		self.earthArmor.on = false
		self.earthArmor = nil
	end
end

function GnollGeomancerSprite:kill()
	MobSprite.kill(self)
	if self.earthArmor ~= nil then
		self.earthArmor.on = false
		self.earthArmor = nil
	end
end

function GnollGeomancerSprite:onComplete(anim: any)
	if anim == self._zap then
		self:idle()
	end
	MobSprite.onComplete(self, anim)
end

function GnollGeomancerSprite:idle()
	MobSprite.idle(self)
	if self.ch ~= nil and hasRockArmor(self.ch) ~= self.isStatue then
		self.isStatue = not self.isStatue
		updateAnims(self)
	end
end

function GnollGeomancerSprite:blood(): number
	return if self.isStatue then 0x555555 else MobSprite.blood(self)
end

return GnollGeomancerSprite
