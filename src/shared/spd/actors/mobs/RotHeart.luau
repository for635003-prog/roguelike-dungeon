-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/RotHeart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Checked by tests/spec/prison_mobs.spec.luau and, as the rot garden places it, by the levelgen
-- fixtures.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local RotHeart = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RotHeart", Mob)

function RotHeart:init()
	Mob.init(self)
	self.spriteClass = J.RotHeartSprite

	self.HT = 80
	self.HP = self.HT
	self._defenseSkill = 0

	self.EXP = 4

	self.state = self.PASSIVE

	local Property = J.Char.Property
	self._properties:add(Property.IMMOVABLE)
	self._properties:add(Property.MINIBOSS)
	self._properties:add(Property.STATIC)

	self.immunities:add(J.ToxicGas)
end

function RotHeart:act(): boolean
	self.alerted = false
	return Mob.act(self)
end

function RotHeart:damage(dmg: number, src: any)
	--TODO: when effect properties are done, change this to FIRE
	if Class.isA(src, J.Burning) then
		self:destroy()
		self.sprite:die()
	else
		Mob.damage(self, dmg, src)
	end
end

function RotHeart:defenseProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	--rot heart spreads less gas in enclosed spaces
	local openNearby = 0
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if not Dungeon.level.solid[self.pos + i] then
			openNearby += 1
		end
	end

	J.GameScene.add(J.Blob.seed(self.pos, 5 + 3 * openNearby, J.ToxicGas))

	return Mob.defenseProc(self, enemy, damage)
end

function RotHeart:beckon(_cell: number)
	--do nothing
end

function RotHeart:getCloser(_target: number): boolean
	return false
end

function RotHeart:destroy()
	Mob.destroy(self)
	local Bestiary = J.Bestiary
	Bestiary.skipCountingEncounters = true
	for _, mob in J.Dungeon.level.mobs:toArray() do
		if Class.isA(mob, J.RotLasher) then
			mob:die(nil)
		end
	end
	Bestiary.skipCountingEncounters = false
end

function RotHeart:die(cause: any)
	Mob.die(self, cause)
	J.Dungeon.level:drop(Class.make(J.Rotberry.Seed), self.pos).sprite:drop()
	--assign score here as player may choose to keep the rotberry seed
	J.Statistics.questScores[1] += 2000
end

function RotHeart:reset(): boolean
	return true
end

function RotHeart:damageRoll(): number
	return 0
end

function RotHeart:attackSkill(_target: any): number
	return 0
end

function RotHeart:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 5)
end

return RotHeart
