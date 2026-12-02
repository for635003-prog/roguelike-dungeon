-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/BlacksmithSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private field `emitter` shares its name with CharSprite's method emitter(), so it is
-- `_emitter` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local BlacksmithSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.BlacksmithSprite", MobSprite)

local Animation = J.MovieClip.Animation

function BlacksmithSprite:init()
	MobSprite.init(self)

	self._emitter = nil

	self:texture(J.Assets.Sprites.TROLL)

	local frames = Class.make(J.TextureFilm, self._texture, 13, 16)

	self._idle = Class.make(Animation, 15, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 1, 2, 2, 2, 3)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(frames, 0)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
end

function BlacksmithSprite:link(ch: any)
	MobSprite.link(self, ch)

	self._emitter = Class.make(J.Emitter)
	self._emitter.autoKill = false
	self._emitter:pos(f32(self.x + 7), f32(self.y + 12))
	self.parent:add(self._emitter)
end

function BlacksmithSprite:update()
	MobSprite.update(self)

	if self._emitter ~= nil then
		self._emitter.visible = self.visible
	end
end

function BlacksmithSprite:onComplete(anim: any)
	MobSprite.onComplete(self, anim)

	if self.visible and self._emitter ~= nil and anim == self._idle then
		local Speck = J.Speck
		self._emitter:burst(Speck.factory(Speck.FORGE), 3)
		if not J.Music.INSTANCE:paused() then
			local Dungeon = J.Dungeon
			local volume = f32(f32(0.2) / Dungeon.level:distance(self.ch.pos, Dungeon.hero.pos))
			J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE, volume, volume, f32(0.8))
		end
	end
end

return BlacksmithSprite
