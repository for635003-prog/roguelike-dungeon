-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Swap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Unused by the original (no class makes one), ported whole. Effect is a private non-static inner
-- class: Class.inner, made with its Swap and sprite.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Actor = J.Actor
local Swap = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Swap", Actor)

function Swap:init(ch1: any, ch2: any)
	Actor.init(self)

	self.ch1 = ch1
	self.ch2 = ch2

	self.delay = f32(J.Dungeon.level:distance(ch1.pos, ch2.pos) * f32(0.1))

	self.eff1 = Class.make(Swap.Effect, self, ch1.sprite, ch1.pos, ch2.pos)
	self.eff2 = Class.make(Swap.Effect, self, ch2.sprite, ch2.pos, ch1.pos)

	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
end

function Swap:act(): boolean
	return false
end

function Swap:finish(eff: any)
	if eff == self.eff1 then
		self.eff1 = nil
	end
	if eff == self.eff2 then
		self.eff2 = nil
	end

	if self.eff1 == nil and self.eff2 == nil then
		Actor.remove(self)
		self:next()

		local ch1, ch2 = self.ch1, self.ch2
		local pos = ch1.pos
		ch1.pos = ch2.pos
		ch2.pos = pos

		local Dungeon = J.Dungeon
		Dungeon.level:occupyCell(ch1)
		Dungeon.level:occupyCell(ch2)

		if ch1 == Dungeon.hero or ch2 == Dungeon.hero then
			Dungeon.observe()
			J.GameScene.updateFog()
		end
	end
end

-- ---------- Swap.Effect ----------

local Visual = J.Visual
local Effect = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Swap$Effect", Visual))
Swap.Effect = Effect

function Effect:init(swap: any, sprite: any, from: number, to: number)
	Visual.init(self, 0, 0, 0, 0)
	self.swap = swap

	self.sprite = sprite

	self:point(sprite:worldToCamera(from))
	self.end_ = sprite:worldToCamera(to)

	local delay = swap.delay
	self.speed:set(f32(2 * f32(self.end_.x - self.x) / delay), f32(2 * f32(self.end_.y - self.y) / delay))
	self.acc:set(f32(-self.speed.x / delay), f32(-self.speed.y / delay))

	self.passed = 0

	sprite.parent:add(self)
end

function Effect:update()
	Visual.update(self)

	self.passed = f32(self.passed + J.Game.elapsed)
	if self.passed < self.swap.delay then
		self.sprite.x = self.x
		self.sprite.y = self.y
	else
		self.sprite:point(self.end_)

		self:killAndErase()
		self.swap:finish(self)
	end
end

return Swap
