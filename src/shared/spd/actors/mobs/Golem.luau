-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Golem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its private Wandering and Hunting are `Golem.Wandering` and `Golem.Hunting`
-- (inner state classes holding their mob as `mob`, as Mob's own). The cast `(GolemSprite) sprite`
-- is the sprite as it is (docs/PORTING.md section 9). Checked against the compiled original by
-- tests/spec/city_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Golem = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Golem", Mob)

local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Golem$Wandering", Mob.Wandering))
Golem.Wandering = Wandering
local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Golem$Hunting", Mob.Hunting))
Golem.Hunting = Hunting

function Golem:init()
	Mob.init(self)
	local Category = J.Generator.Category
	local Property = J.Char.Property

	self.spriteClass = J.GolemSprite

	self.HT = 120
	self.HP = self.HT
	self._defenseSkill = 15

	self.EXP = 12
	self.maxLvl = 22

	self.loot = J.Random.oneOf(Category.WEAPON, Category.ARMOR)
	self._lootChance = f32(0.2) --initially, see lootChance()

	self._properties:add(Property.INORGANIC)
	self._properties:add(Property.LARGE)

	self.WANDERING = Class.make(Wandering, self)
	self.HUNTING = Class.make(Hunting, self)

	self.teleporting = false
	self.selfTeleCooldown = 0
	self.enemyTeleCooldown = 0
end

function Golem:damageRoll(): number
	return J.Random.NormalIntRange(25, 30)
end

function Golem:attackSkill(_target: any): number
	return 28
end

function Golem:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 12)
end

function Golem:lootChance(): number
	--each drop makes future drops 1/3 as likely
	-- so loot chance looks like: 1/5, 1/15, 1/45, 1/135, etc.
	local mult = f32(f32(1 / 3) ^ J.Dungeon.LimitedDrops.GOLEM_EQUIP.count)
	return f32(Mob.lootChance(self) * mult)
end

function Golem:rollToDropLoot()
	J.Imp.Quest.oldProcess(self)
	Mob.rollToDropLoot(self)
end

function Golem:createLoot(): any
	local Generator = J.Generator
	J.Dungeon.LimitedDrops.GOLEM_EQUIP.count += 1
	--uses probability tables for demon halls
	if self.loot == Generator.Category.WEAPON then
		return Generator.randomWeapon(5, true)
	else
		return Generator.randomArmor(5)
	end
end

local TELEPORTING = "teleporting"
local SELF_COOLDOWN = "self_cooldown"
local ENEMY_COOLDOWN = "enemy_cooldown"

function Golem:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(TELEPORTING, self.teleporting)
	bundle:put(SELF_COOLDOWN, self.selfTeleCooldown)
	bundle:put(ENEMY_COOLDOWN, self.enemyTeleCooldown)
end

function Golem:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.teleporting = bundle:getBoolean(TELEPORTING)
	self.selfTeleCooldown = bundle:getInt(SELF_COOLDOWN)
	self.enemyTeleCooldown = bundle:getInt(ENEMY_COOLDOWN)
end

function Golem:act(): boolean
	self.selfTeleCooldown -= 1
	self.enemyTeleCooldown -= 1
	if self.teleporting then
		self.sprite:teleParticles(false)
		if not self:selfTeleport(self.target) then
			--try one more time
			self.target = J.Dungeon.level:randomDestination(self)
			self:selfTeleport(self.target)
		end
		self.teleporting = false
		self:spend(J.Actor.TICK)
		return true
	end
	return Mob.act(self)
end

-- private boolean selfTeleport(int cell)
function Golem:selfTeleport(cell: number): boolean
	if J.Actor.findChar(cell) == nil and J.Dungeon.level.openSpace[cell] then
		local pin = self:buff(J.PinCushion)
		if pin ~= nil then
			pin:detach()
		end
		J.ScrollOfTeleportation.appear(self, cell)
		self.selfTeleCooldown = 100
		return true
	end
	return false
end

function Golem:onZapComplete()
	self:teleportEnemy()
	self:next()
end

function Golem:teleportEnemy()
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local enemy = self.enemy
	self:spend(J.Actor.TICK)

	local bestPos = enemy.pos
	for _, i in J.PathFinder.NEIGHBOURS8 do
		local pos = self.pos
		if
			level.passable[pos + i]
			and J.Actor.findChar(pos + i) == nil
			and (level.openSpace[pos + i] or not J.Char.hasProp(enemy, J.Char.Property.LARGE))
			and level:trueDistance(pos + i, enemy.pos) > level:trueDistance(bestPos, enemy.pos)
		then
			bestPos = pos + i
		end
	end

	if enemy:buff(J.MagicImmune) ~= nil then
		bestPos = enemy.pos
	end

	if bestPos ~= enemy.pos then
		J.ScrollOfTeleportation.appear(enemy, bestPos)
		if Class.isA(enemy, J.Hero) then
			enemy:interrupt()
			Dungeon.observe()
			J.GameScene.updateFog()
		end
	end

	self.enemyTeleCooldown = 20
end

-- private boolean canTele(int target)
function Golem:canTele(target: number): boolean
	if self.enemyTeleCooldown > 0 then
		return false
	end
	local PathFinder = J.PathFinder
	local level = J.Dungeon.level
	PathFinder.buildDistanceMap(target, J.BArray.not_(level.solid, nil), level:distance(self.pos, target) + 1)
	--zaps can go around blocking terrain, but not through it
	if PathFinder.distance[self.pos] == Jm.INT_MAX then
		return false
	end
	return true
end

-- ---------------- Wandering ----------------

function Wandering:continueWandering(): boolean
	local mob = self.mob
	local TICK = J.Actor.TICK
	mob.enemySeen = false

	local oldPos = mob.pos
	if mob.target ~= -1 and mob:getCloser(mob.target) then
		mob:spend(f32(1 / mob:speed()))
		return mob:moveSprite(oldPos, mob.pos)
	elseif not J.Dungeon.bossLevel() and mob.target ~= -1 and mob.target ~= mob.pos and mob.selfTeleCooldown <= 0 then
		mob.sprite:teleParticles(true)
		mob.teleporting = true
		mob:spend(2 * TICK)
	else
		mob.target = self:randomDestination()
		mob:spend(TICK)
	end

	return true
end

-- ---------------- Hunting ----------------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local enemy = mob.enemy
	if not enemyInFOV or mob:canAttack(enemy) then
		return Mob.Hunting.act(self, enemyInFOV, justAlerted)
	else
		if self:handleRecentAttackers() then
			return self:act(true, justAlerted)
		end
		enemy = mob.enemy

		local Char = J.Char
		mob.enemySeen = true
		mob.target = enemy.pos

		local oldPos = mob.pos

		-- the original's two zap branches, kept apart
		-- selene: allow(if_same_then_else)
		if
			mob:distance(enemy) >= 1
			and J.Random.Int(100 // mob:distance(enemy)) == 0
			and not Char.hasProp(enemy, Char.Property.IMMOVABLE)
			and mob:canTele(mob.target)
		then
			if mob.sprite ~= nil and (mob.sprite.visible or enemy.sprite.visible) then
				mob.sprite:zap(enemy.pos)
				return false
			else
				mob:teleportEnemy()
				return true
			end
		elseif mob:getCloser(mob.target) then
			mob:spend(f32(1 / mob:speed()))
			return mob:moveSprite(oldPos, mob.pos)
		elseif not Char.hasProp(enemy, Char.Property.IMMOVABLE) and mob:canTele(mob.target) then
			if mob.sprite ~= nil and (mob.sprite.visible or enemy.sprite.visible) then
				mob.sprite:zap(enemy.pos)
				return false
			else
				mob:teleportEnemy()
				return true
			end
		else
			--attempt to swap targets if the current one can't be reached or teleported
			return self:handleUnreachableTarget(enemyInFOV, justAlerted)
		end
	end
end

function Hunting:handleUnreachableTarget(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local result = Mob.Hunting.handleUnreachableTarget(self, enemyInFOV, justAlerted)

	--try to self-teleport in these cases, unless we're in stealth gameplay (no random TP there)
	if mob.state == mob.WANDERING and not Class.isA(mob.state, Mob.StealthGameplayWandering) then
		mob.target = J.Dungeon.level:randomDestination(mob)
		if not J.Dungeon.bossLevel() and mob.target ~= -1 and mob.target ~= mob.pos and mob.selfTeleCooldown <= 0 then
			mob.sprite:teleParticles(true)
			mob.teleporting = true
			mob:spend(J.Actor.TICK) --already spent a turn swapping states, so just 1 here
		end
	end

	return result
end

return Golem
