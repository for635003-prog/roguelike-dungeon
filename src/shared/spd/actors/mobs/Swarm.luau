-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Swarm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(clone, delay) puts the clone on the level (and adds its sprite and actor when a
-- scene is up): without GameScene, Dungeon.level.mobs.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Swarm = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Swarm", Mob)

local SPLIT_DELAY = 1

local GENERATION = "generation"

function Swarm:init()
	Mob.init(self)
	self.spriteClass = J.SwarmSprite

	self.HT = 50
	self.HP = self.HT
	self._defenseSkill = 5

	self.EXP = 3
	self.maxLvl = 9

	self.flying = true

	self.loot = J.PotionOfHealing
	self._lootChance = f32(0.1667) --by default, see lootChance()

	self.generation = 0
end

function Swarm:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(GENERATION, self.generation)
end

function Swarm:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.generation = bundle:getInt(GENERATION)
	if self.generation > 0 then
		self.EXP = 0
	end
end

function Swarm:die(cause: any)
	self.flying = false
	Mob.die(self, cause)
end

function Swarm:damageRoll(): number
	return J.Random.NormalIntRange(1, 4)
end

function Swarm:defenseProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local level = Dungeon.level

	if self.HP >= damage + 2 then
		local candidates = Class.make(J.ArrayList)

		local neighbours = J.JArray.of(self.pos + 1, self.pos - 1, self.pos + level:width(), self.pos - level:width())
		for _, n in neighbours do
			if
				not level.solid[n]
				and Actor.findChar(n) == nil
				and (level.passable[n] or level.avoid[n])
				and (not self:properties():contains(J.Char.Property.LARGE) or level.openSpace[n])
			then
				candidates:add(n)
			end
		end

		if candidates:size() > 0 then
			local clone = self:split()
			clone.pos = J.Random.element(candidates)
			clone.state = clone.HUNTING
			--we add before assigning HP due to ascension
			J.GameScene.add(clone, SPLIT_DELAY)

			clone.HP = Jm.idiv(self.HP - damage, 2)
			Actor.add(Class.make(J.Pushing, clone, self.pos, clone.pos))

			level:occupyCell(clone)

			self.HP -= clone.HP
		end
	end

	return Mob.defenseProc(self, enemy, damage)
end

function Swarm:attackSkill(_target: any): number
	return 10
end

function Swarm:split(): any
	local Buff = J.Buff
	local clone = Class.make(Swarm)
	clone.generation = self.generation + 1
	clone.EXP = 0
	local Burning = J.Burning
	if self:buff(Burning) ~= nil then
		Buff.affect(clone, Burning):reignite(clone)
	end
	if self:buff(J.Poison) ~= nil then
		Buff.affect(clone, J.Poison):set(3)
	end
	for _, b in self:buffs() do
		if b.revivePersists then
			Buff.affect(clone, Class.of(b))
		end
	end
	return clone
end

function Swarm:lootChance(): number
	self._lootChance = f32(1 / (6 * (self.generation + 1)))
	return f32(f32(Mob.lootChance(self) * f32(5 - J.Dungeon.LimitedDrops.SWARM_HP.count)) / 5)
end

function Swarm:createLoot(): any
	J.Dungeon.LimitedDrops.SWARM_HP.count += 1
	return Mob.createLoot(self)
end

return Swarm
