-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/PylonSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local PylonSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.PylonSprite", MobSprite)

local Animation = J.MovieClip.Animation

function PylonSprite:init()
	MobSprite.init(self)

	self.perspectiveRaise = f32(5 / 16) --1 pixel less
	self.renderShadow = false

	self:texture(J.Assets.Sprites.PYLON)

	local frames = Class.make(J.TextureFilm, self._texture, 10, 20)

	self._idle = Class.make(Animation, 1, false)
	self._idle:frames(frames, 0)

	self.activeIdle = Class.make(Animation, 1, false)
	self.activeIdle:frames(frames, 1)

	self.run = self._idle:clone()

	self._attack = self._idle:clone()

	self._die = Class.make(Animation, 1, false)
	self._die:frames(frames, 2)

	self:play(self._idle)
end

function PylonSprite:blood(): number
	return 0xFFFFFF88
end

function PylonSprite:link(ch: any)
	MobSprite.link(self, ch)
	if Class.isA(ch, J.Pylon) and ch.alignment == J.Char.Alignment.ENEMY then
		self:activate()
	end
	self.renderShadow = false
end

function PylonSprite:place(cell: number)
	if self.parent ~= nil then
		self.parent:bringToFront(self)
	end
	MobSprite.place(self, cell)
end

function PylonSprite:activate()
	self._idle = self.activeIdle:clone()
	self:idle()
end

-- play(Animation anim); play(anim, force) is MovieClip's
function PylonSprite:play(anim: any, ...: any)
	if select("#", ...) > 0 then
		MobSprite.play(self, anim, ...)
		return
	end
	if anim == self._die then
		self:turnTo(self.ch.pos, self.ch.pos + 1) --always face right to merge with custom tiles
		self:emitter():burst(J.BlastParticle.FACTORY, 20)
		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
	end
	MobSprite.play(self, anim)
end

function PylonSprite:onComplete(anim: any)
	if anim == self._attack then
		self:flash()
	end
	MobSprite.onComplete(self, anim)
end

return PylonSprite
