-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Piranha.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Sleeping, Wandering and Hunting states are `Piranha.Sleeping` and so on, extending
-- Mob's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Piranha = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Piranha", Mob)

local function state(name: string, super: any): any
	return Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Piranha$" .. name, super))
end

local Sleeping = state("Sleeping", Mob.Sleeping)
local Wandering = state("Wandering", Mob.Wandering)
local Hunting = state("Hunting", Mob.Hunting)
Piranha.Sleeping = Sleeping
Piranha.Wandering = Wandering
Piranha.Hunting = Hunting

function Piranha:init()
	Mob.init(self)
	local Dungeon = J.Dungeon
	self.spriteClass = J.PiranhaSprite

	self.baseSpeed = 2

	self.EXP = 0

	self.loot = J.MysteryMeat
	self._lootChance = 1

	self.SLEEPING = Class.make(Sleeping, self)
	self.WANDERING = Class.make(Wandering, self)
	self.HUNTING = Class.make(Hunting, self)

	self.state = self.SLEEPING

	for _, c in Class.make(J.BlobImmunity):immunities() do
		if c ~= J.Electricity and c ~= J.Freezing then
			self.immunities:add(c)
		end
	end
	self.immunities:add(J.Burning)

	-- the constructor's body
	self.HT = 10 + Dungeon.depth * 5
	self.HP = self.HT
	self._defenseSkill = 10 + Dungeon.depth * 2
end

function Piranha:act(): boolean
	local Dungeon = J.Dungeon
	if not Dungeon.level.water[self.pos] or self.flying then
		if self.sprite ~= nil and self:buff(J.Levitation) ~= nil then
			local Speck = J.Speck
			self.sprite:emitter():burst(Speck.factory(Speck.JET), 10)
		end
		self:dieOnLand()
		return true
	else
		return Mob.act(self)
	end
end

function Piranha:damageRoll(): number
	local depth = J.Dungeon.depth
	return J.Random.NormalIntRange(depth, 4 + depth * 2)
end

function Piranha:attackSkill(_target: any): number
	return 20 + J.Dungeon.depth * 2
end

function Piranha:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, J.Dungeon.depth)
end

function Piranha:surprisedBy(enemy: any, attacking: boolean?): boolean
	if attacking == nil then
		attacking = true
	end
	local Dungeon = J.Dungeon
	if enemy == Dungeon.hero and (not attacking or enemy:canSurpriseAttack()) then
		if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
			self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
			Dungeon.level:updateFieldOfView(self, self.fieldOfView)
		end
		return self.state == self.SLEEPING or not self.fieldOfView[enemy.pos] or enemy.invisible > 0
	end
	return Mob.surprisedBy(self, enemy, attacking)
end

function Piranha:dieOnLand()
	self:die(nil)
end

function Piranha:die(cause: any)
	Mob.die(self, cause)

	J.Statistics.piranhasKilled += 1
	J.Badges.validatePiranhasKilled()
end

function Piranha:spawningWeight(): number
	return 0
end

function Piranha:reset(): boolean
	return true
end

function Piranha:getCloser(target: number): boolean
	if self.rooted then
		return false
	end

	local Dungeon = J.Dungeon
	local water = J.BArray.and_(Dungeon.level.water, Dungeon.level.passable, nil)
	local step = Dungeon.findStep(self, target, water, self.fieldOfView, true)
	if step ~= -1 then
		self:move(step)
		return true
	else
		return false
	end
end

function Piranha:getFurther(target: number): boolean
	local Dungeon = J.Dungeon
	local water = J.BArray.and_(Dungeon.level.water, Dungeon.level.passable, nil)
	local step = Dungeon.flee(self, target, water, self.fieldOfView, true)
	if step ~= -1 then
		self:move(step)
		return true
	else
		return false
	end
end

--if there is not a path to the enemy, piranhas act as if they can't see them
local function pathThroughWater(st: any, enemyInFOV: boolean): boolean
	if enemyInFOV then
		local mob = st.mob
		local PathFinder = J.PathFinder
		PathFinder.buildDistanceMap(mob.enemy.pos, J.Dungeon.level.water, mob.viewDistance)
		enemyInFOV = PathFinder.distance[mob.pos] ~= Jm.INT_MAX
	end
	return enemyInFOV
end

function Sleeping:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	return Mob.Sleeping.act(self, pathThroughWater(self, enemyInFOV), justAlerted)
end

function Wandering:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	return Mob.Wandering.act(self, pathThroughWater(self, enemyInFOV), justAlerted)
end

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	return Mob.Hunting.act(self, pathThroughWater(self, enemyInFOV), justAlerted)
end

function Piranha.random(): any
	local RatSkull = J.RatSkull
	local multiplier = RatSkull.exoticChanceMultiplier()
	local altChance = f32(f32(1 / f32(50)) * multiplier)
	if J.Random.Float() < altChance then
		return Class.make(J.PhantomPiranha)
	else
		return Class.make(Piranha)
	end
end

return Piranha
