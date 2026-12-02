-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DM200.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its private inner Hunting is `DM200.Hunting`, holding its mob as `mob`. The
-- private zap() is a local function: Java does not dispatch private methods, so DM201's own zap
-- never stands in for it. Checked against the compiled original by tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local DM200 = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM200", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM200$Hunting", Mob.Hunting))
DM200.Hunting = Hunting

function DM200:init()
	Mob.init(self)
	local Category = J.Generator.Category
	local Property = J.Char.Property
	self.spriteClass = J.DM200Sprite

	self.HT = 80
	self.HP = self.HT
	self._defenseSkill = 12

	self.EXP = 9
	self.maxLvl = 17

	self.loot = J.Random.oneOf(Category.WEAPON, Category.ARMOR)
	self._lootChance = f32(0.2) --initially, see lootChance()

	self._properties:add(Property.INORGANIC)
	self._properties:add(Property.LARGE)

	self.HUNTING = Class.make(Hunting, self)

	self.ventCooldown = 0
end

function DM200:damageRoll(): number
	return J.Random.NormalIntRange(10, 25)
end

function DM200:attackSkill(_target: any): number
	return 20
end

function DM200:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 8)
end

function DM200:lootChance(): number
	--each drop makes future drops 1/3 as likely
	-- so loot chance looks like: 1/5, 1/15, 1/45, 1/135, etc.
	return f32(Mob.lootChance(self) * f32(f32(1 / 3) ^ J.Dungeon.LimitedDrops.DM200_EQUIP.count))
end

function DM200:createLoot(): any
	local Generator = J.Generator
	J.Dungeon.LimitedDrops.DM200_EQUIP.count += 1
	--uses probability tables for dwarf city
	if self.loot == Generator.Category.WEAPON then
		return Generator.randomWeapon(4, true)
	else
		return Generator.randomArmor(4)
	end
end

local VENT_COOLDOWN = "vent_cooldown"

function DM200:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(VENT_COOLDOWN, self.ventCooldown)
end

function DM200:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.ventCooldown = bundle:getInt(VENT_COOLDOWN)
end

function DM200:act(): boolean
	self.ventCooldown -= 1
	return Mob.act(self)
end

-- private void zap()
local function zap(self: any)
	local Ballistica = J.Ballistica
	local GameScene, Blob, ToxicGas = J.GameScene, J.Blob, J.ToxicGas
	self:spend(J.Actor.TICK)
	self.ventCooldown = 30

	local trajectory = Class.make(Ballistica, self.pos, self.enemy.pos, Ballistica.STOP_TARGET)

	for _, i in trajectory:subPath(0, trajectory.dist) do
		GameScene.add(Blob.seed(i, 20, ToxicGas))
	end
	GameScene.add(Blob.seed(trajectory.collisionPos, 100, ToxicGas))
end

function DM200:onZapComplete()
	zap(self)
	self:next()
end

function DM200:canVent(target: number): boolean
	local Dungeon, PathFinder = J.Dungeon, J.PathFinder
	if self.ventCooldown > 0 then
		return false
	end
	PathFinder.buildDistanceMap(
		target,
		J.BArray.not_(Dungeon.level.solid, nil),
		Dungeon.level:distance(self.pos, target) + 1
	)
	--vent can go around blocking terrain, but not through it
	if PathFinder.distance[self.pos] == Jm.INT_MAX then
		return false
	end
	return true
end

-- ---------- DM200.Hunting (private inner, a Mob.Hunting) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if not enemyInFOV or mob:canAttack(mob.enemy) then
		return Mob.Hunting.act(self, enemyInFOV, justAlerted)
	else
		if self:handleRecentAttackers() then
			return self:act(true, justAlerted)
		end

		mob.enemySeen = true
		mob.target = mob.enemy.pos

		local oldPos = mob.pos

		-- selene: allow(if_same_then_else)
		if
			mob:distance(mob.enemy) >= 1
			and J.Random.Int(100 // mob:distance(mob.enemy)) == 0
			and mob:canVent(mob.target)
		then
			if mob.sprite ~= nil and (mob.sprite.visible or mob.enemy.sprite.visible) then
				mob.sprite:zap(mob.enemy.pos)
				return false
			else
				zap(mob)
				return true
			end
		elseif mob:getCloser(mob.target) then
			mob:spend(f32(1 / mob:speed()))
			return mob:moveSprite(oldPos, mob.pos)
		elseif mob:canVent(mob.target) then
			if mob.sprite ~= nil and (mob.sprite.visible or mob.enemy.sprite.visible) then
				mob.sprite:zap(mob.enemy.pos)
				return false
			else
				zap(mob)
				return true
			end
		else
			--attempt to swap targets if the current one can't be reached or vented at
			return self:handleUnreachableTarget(enemyInFOV, justAlerted)
		end
	end
end

return DM200
