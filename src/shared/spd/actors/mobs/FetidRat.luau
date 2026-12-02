-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/FetidRat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its Wandering is `FetidRat.Wandering`. GameScene.add(Blob) puts the gas in the actor list:
-- Actor.add without GameScene (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Rat = J.Rat
local FetidRat = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FetidRat", Rat)

local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FetidRat$Wandering", J.Mob.Wandering))
FetidRat.Wandering = Wandering

function FetidRat:init()
	Rat.init(self)
	self.spriteClass = J.FetidRatSprite

	self.HT = 20
	self.HP = self.HT
	self._defenseSkill = 5

	self.EXP = 4

	self.WANDERING = Class.make(Wandering, self)
	self.state = self.WANDERING

	self._properties:add(J.Char.Property.MINIBOSS)
	self._properties:add(J.Char.Property.DEMONIC)

	self.immunities:add(J.StenchGas)
end

function FetidRat:attackSkill(_target: any): number
	return 12
end

function FetidRat:drRoll(): number
	return Rat.drRoll(self) + J.Random.NormalIntRange(0, 2)
end

function FetidRat:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	damage = Rat.attackProc(self, enemy, damage)
	if J.Random.Int(3) == 0 then
		local Ooze = J.Ooze
		J.Buff.affect(enemy, Ooze):set(Ooze.DURATION)
		--score loss is on-hit instead of on-attack because it's tied to ooze
		if enemy == Dungeon.hero and not Dungeon.level.water[enemy.pos] then
			J.Statistics.questScores[0] -= 50
		end
	end

	return damage
end

function FetidRat:defenseProc(enemy: any, damage: number): number
	local gas = J.Blob.seed(self.pos, 20, J.StenchGas)
	J.GameScene.add(gas)
	return Rat.defenseProc(self, enemy, damage)
end

function FetidRat:die(cause: any)
	Rat.die(self, cause)
	J.Ghost.Quest.process()
end

function Wandering:randomDestination(): number
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	--of two potential wander positions, picks the one closest to the hero
	local pos1 = J.Mob.Wandering.randomDestination(self)
	local pos2 = J.Mob.Wandering.randomDestination(self)
	PathFinder.buildDistanceMap(Dungeon.hero.pos, Dungeon.level.passable)
	if PathFinder.distance[pos2] < PathFinder.distance[pos1] then
		return pos2
	else
		return pos1
	end
end

return FetidRat
