-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/FireImbue.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `Dungeon.level.set(...)` is Level's static set, as the original calls it.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local FireImbue = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.FireImbue", Buff)

FireImbue.DURATION = 50

function FireImbue:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true

	self.left = 0

	self._immunities:add(J.Burning)
end

local LEFT = "left"

function FireImbue:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function FireImbue:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
end

function FireImbue:set(duration: number)
	self.left = duration
end

function FireImbue:extend(duration: number)
	self.left = f32(self.left + duration)
end

function FireImbue:act(): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	if Dungeon.level.map[self.target.pos] == Terrain.GRASS then
		J.Level.set(self.target.pos, Terrain.EMBERS)
		J.GameScene.updateMap(self.target.pos)
	end

	self:spend(J.Actor.TICK)
	self.left = f32(self.left - J.Actor.TICK)
	if self.left <= 0 then
		self:detach()
	end

	return true
end

function FireImbue:proc(enemy: any)
	if J.Random.Int(2) == 0 then
		Buff.affect(enemy, J.Burning):reignite(enemy)
	end

	enemy.sprite:emitter():burst(J.FlameParticle.FACTORY, 2)
end

function FireImbue:icon(): number
	return J.BuffIndicator.IMBUE
end

function FireImbue:tintIcon(icon: any)
	icon:hardlight(2, 0.75, 0)
end

function FireImbue:iconFadePercent(): number
	return math.max(0, f32(f32(FireImbue.DURATION - self.left) / FireImbue.DURATION))
end

function FireImbue:iconTextDisplay(): string
	return tostring(Jm.toInt(self.left))
end

function FireImbue:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self.left))
end

function FireImbue:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		Buff.detach(target, J.Burning)
		return true
	else
		return false
	end
end

return FireImbue
