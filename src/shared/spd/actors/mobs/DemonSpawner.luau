-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DemonSpawner.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. `spawnCooldown` is a float: its sums go through f32. Checked against the
-- compiled original by tests/spec/halls_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local DemonSpawner = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DemonSpawner", Mob)

function DemonSpawner:init()
	Mob.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.SpawnerSprite

	self.HT = 120
	self.HP = self.HT
	self._defenseSkill = 0

	self.EXP = 15
	self.maxLvl = 29

	self.state = self.PASSIVE

	self.loot = J.PotionOfHealing
	self._lootChance = 1

	self._properties:add(Property.IMMOVABLE)
	self._properties:add(Property.MINIBOSS)
	self._properties:add(Property.DEMONIC)
	self._properties:add(Property.STATIC)

	self.spawnCooldown = 0

	--pre-v3.3.0 , leftover from when these could record their spawn on act
	self.spawnRecorded = false
end

function DemonSpawner:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 12)
end

function DemonSpawner:beckon(_cell: number)
	--do nothing
end

function DemonSpawner:reset(): boolean
	return true
end

function DemonSpawner:act(): boolean
	local Dungeon, Actor = J.Dungeon, J.Actor
	if not self.spawnRecorded then
		J.Statistics.spawnersAlive += 1
		self.spawnRecorded = true
	end

	if Dungeon.hero:buff(J.AscensionChallenge) ~= nil and self.spawnCooldown > 20 then
		self.spawnCooldown = 20
	end

	self.spawnCooldown = f32(self.spawnCooldown - 1)
	if self.spawnCooldown <= 0 then
		--we don't want spawners to store multiple ripper demons
		if self.spawnCooldown < -20 then
			self.spawnCooldown = -20
		end

		local candidates = Class.make(J.ArrayList)
		for _, n in J.PathFinder.NEIGHBOURS8 do
			if Dungeon.level.passable[self.pos + n] and Actor.findChar(self.pos + n) == nil then
				candidates:add(self.pos + n)
			end
		end

		if not candidates:isEmpty() then
			local spawn = Class.make(J.RipperDemon)

			spawn.pos = J.Random.element(candidates)
			spawn.state = spawn.HUNTING

			J.GameScene.add(spawn, 1)
			Dungeon.level:occupyCell(spawn)

			if self.sprite.visible then
				Actor.add(Class.make(J.Pushing, spawn, self.pos, spawn.pos))
			end

			self.spawnCooldown = f32(self.spawnCooldown + 60)
			if Dungeon.depth > 21 then
				--60/53.33/46.67/40 turns to spawn on floor 21/22/23/24
				self.spawnCooldown = f32(self.spawnCooldown - math.min(20, (Dungeon.depth - 21) * 6.67))
			end
		end
	end
	self.alerted = false
	return Mob.act(self)
end

function DemonSpawner:damage(dmg: number, src: any)
	if dmg >= 20 then
		--takes 20/21/22/23/24/25/26/27/28/29/30 dmg
		-- at   20/22/25/29/34/40/47/55/64/74/85 incoming dmg
		dmg = 19 + Jm.toInt(math.sqrt(8 * (dmg - 19) + 1) - 1) // 2
	end
	self.spawnCooldown = f32(self.spawnCooldown - dmg)
	Mob.damage(self, dmg, src)
end

function DemonSpawner:landmark(): any
	return J.Notes.Landmark.DEMON_SPAWNER
end

function DemonSpawner:die(cause: any)
	if self.spawnRecorded then
		J.Statistics.spawnersAlive -= 1
		J.Notes.remove(self:landmark())
	end
	J.GLog.h(J.Messages.get(self, "on_death"))
	Mob.die(self, cause)
end

DemonSpawner.SPAWN_COOLDOWN = "spawn_cooldown"
DemonSpawner.SPAWN_RECORDED = "spawn_recorded"

function DemonSpawner:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(DemonSpawner.SPAWN_COOLDOWN, self.spawnCooldown)
	bundle:put(DemonSpawner.SPAWN_RECORDED, self.spawnRecorded)
end

function DemonSpawner:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.spawnCooldown = bundle:getFloat(DemonSpawner.SPAWN_COOLDOWN)
	self.spawnRecorded = bundle:getBoolean(DemonSpawner.SPAWN_RECORDED)
end

return DemonSpawner
