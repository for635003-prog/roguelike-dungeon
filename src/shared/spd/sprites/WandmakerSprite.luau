-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/WandmakerSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private field `shield` (a ShieldHalo the class never sets) hides CharSprite's; it is left
-- out, so the SHIELDED state works on CharSprite's field, as the original's does.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MobSprite = J.MobSprite
local WandmakerSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.WandmakerSprite", MobSprite)

local Animation = J.MovieClip.Animation

function WandmakerSprite:init()
	MobSprite.init(self)

	self:texture(J.Assets.Sprites.MAKER)

	local frames = Class.make(J.TextureFilm, self._texture, 12, 14)

	self._idle = Class.make(Animation, 10, true)
	self._idle:frames(frames, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 3, 3, 3, 3, 3, 2, 1)

	self.run = Class.make(Animation, 20, true)
	self.run:frames(frames, 0)

	self._die = Class.make(Animation, 20, false)
	self._die:frames(frames, 0)

	self:play(self._idle)
end

function WandmakerSprite:link(ch: any)
	MobSprite.link(self, ch)
	self:add(J.CharSprite.State.SHIELDED)
end

function WandmakerSprite:die()
	MobSprite.die(self)

	self:processStateRemoval(J.CharSprite.State.SHIELDED)
	self:emitter():start(J.ElmoParticle.FACTORY, f32(0.03), 60)

	if self.visible then
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	end
end

return WandmakerSprite
