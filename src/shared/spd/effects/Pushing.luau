-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Pushing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new Pushing(ch, from, to) and new Pushing(ch, from, to, callback) are one init. Effect is a
-- non-static inner class (Java's Pushing.this): Class.inner, made with its Pushing. Its field
-- `end` is `end_` (a Luau keyword). As in the original, `effect` is never assigned, and a push
-- with no sprite in a scene (headless) removes itself and never calls its callback.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Actor = J.Actor
local Pushing = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Pushing", Actor)

function Pushing:init(ch: any, from: number, to: number, callback: (() -> ())?)
	Actor.init(self)
	self._actPriority = Actor.VFX_PRIO + 10

	self.effect = nil

	self.ch = ch
	self.sprite = ch.sprite
	self.from = from
	self.to = to
	self.callback = nil
	if ch == J.Dungeon.hero then
		J.Camera.main:panFollow(ch.sprite, 20)
	end

	self.callback = callback
end

function Pushing:act(): boolean
	Actor.remove(self)

	local sprite = self.sprite
	if sprite ~= nil and sprite.parent ~= nil then
		local heroFOV = J.Dungeon.level.heroFOV
		if heroFOV[self.from] or heroFOV[self.to] then
			sprite.visible = true
		end
		if self.effect == nil then
			Class.make(Pushing.Effect, self)
		end
	else
		return true
	end

	-- so that all pushing effects at the same time go simultaneously
	for _, actor in Actor.all() do
		if Class.isA(actor, Pushing) and actor:cooldown() == 0 then
			return true
		end
	end
	return false
end

function Pushing.pushingExistsForChar(ch: any): boolean
	for _, a in Actor.all() do
		if Class.isA(a, Pushing) and a.ch == ch then
			return true
		end
	end
	return false
end

-- ---------- Pushing.Effect ----------

local Visual = J.Visual
local Effect = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Pushing$Effect", Visual))
Pushing.Effect = Effect

local DELAY = f32(0.15)

function Effect:init(pushing: any)
	Visual.init(self, 0, 0, 0, 0)
	self.pushing = pushing

	local sprite = pushing.sprite
	self:point(sprite:worldToCamera(pushing.from))
	self.end_ = sprite:worldToCamera(pushing.to)

	self.speed:set(f32(2 * f32(self.end_.x - self.x) / DELAY), f32(2 * f32(self.end_.y - self.y) / DELAY))
	self.acc:set(f32(-self.speed.x / DELAY), f32(-self.speed.y / DELAY))

	self.delay = 0

	if sprite.parent ~= nil then
		sprite.parent:add(self)
	end
end

function Effect:update()
	Visual.update(self)

	local pushing = self.pushing
	local sprite = pushing.sprite
	self.delay = f32(self.delay + J.Game.elapsed)
	if self.delay < DELAY then
		sprite.x = self.x
		sprite.y = self.y
	else
		sprite:point(self.end_)

		self:killAndErase()
		Actor.remove(pushing)
		if pushing.callback ~= nil then
			pushing.callback()
		end
		J.GameScene.sortMobSprites()

		pushing:next()
	end
end

return Pushing
