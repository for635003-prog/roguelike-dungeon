-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollSapper.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its inner Hunting and Wandering are `GnollSapper.Hunting` and
-- `GnollSapper.Wandering`, holding their mob as `mob` (Mob.luau's header). The private fields
-- `partnerID`, `abilityCooldown` and `lastAbilityWasRockfall` are fields of the instance. Checked
-- against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local GnollSapper = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollSapper", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollSapper$Hunting", Mob.Hunting))
GnollSapper.Hunting = Hunting
local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollSapper$Wandering", Mob.Wandering))
GnollSapper.Wandering = Wandering

function GnollSapper:init()
	Mob.init(self)
	--always acts after guards, makes it easier to kite them into attacks
	self._actPriority = J.Actor.MOB_PRIO - 1

	self.spriteClass = J.GnollSapperSprite

	self.HT = 45
	self.HP = self.HT
	self._defenseSkill = 15

	self.EXP = 10
	self.maxLvl = -2

	self._properties:add(J.Char.Property.MINIBOSS)

	self.HUNTING = Class.make(Hunting, self)
	self.WANDERING = Class.make(Wandering, self)
	self.state = self.SLEEPING

	self.spawnPos = 0
	self.partnerID = -1

	self.abilityCooldown = J.Random.NormalIntRange(4, 6)
	self.lastAbilityWasRockfall = false

	self.throwingRockFromPos = -1
	self.throwingRockToPos = -1
end

function GnollSapper:linkPartner(c: any)
	self:losePartner()
	self.partnerID = c:id()
	-- GnollGuard and GnollGeomancer each have their own linkSapper
	if Class.isA(c, J.GnollGuard) or Class.isA(c, J.GnollGeomancer) then
		c:linkSapper(self)
	end
end

function GnollSapper:losePartner()
	local Actor = J.Actor
	if self.partnerID ~= -1 then
		-- GnollGuard and GnollGeomancer each have their own loseSapper
		if
			Class.isA(Actor.findById(self.partnerID), J.GnollGuard)
			or Class.isA(Actor.findById(self.partnerID), J.GnollGeomancer)
		then
			Actor.findById(self.partnerID):loseSapper()
		end
		self.partnerID = -1
	end
end

function GnollSapper:getPartner(): any
	return J.Actor.findById(self.partnerID)
end

function GnollSapper:die(cause: any)
	Mob.die(self, cause)
	self:losePartner()
end

function GnollSapper:damageRoll(): number
	return J.Random.NormalIntRange(1, 6)
end

function GnollSapper:attackSkill(_target: any): number
	return 18
end

function GnollSapper:damage(dmg: number, src: any)
	Mob.damage(self, dmg, src)
	-- int -= float: the float difference, cast back to int
	self.abilityCooldown = Jm.toInt(f32(self.abilityCooldown - f32(dmg / f32(10))))
end

function GnollSapper:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 6)
end

function GnollSapper:reset(): boolean
	return true
end

function GnollSapper:spawningWeight(): number
	return 0
end

function GnollSapper:act(): boolean
	if self.throwingRockFromPos ~= -1 then
		local attacked = J.Dungeon.level.map[self.throwingRockFromPos] == J.Terrain.MINE_BOULDER

		if attacked then
			J.GnollGeomancer.doRockThrowAttack(self, self.throwingRockFromPos, self.throwingRockToPos)
		end

		self.throwingRockFromPos = -1
		self.throwingRockToPos = -1

		self:spend(J.Actor.TICK)
		return not attacked
	else
		return Mob.act(self)
	end
end

-- ---------- GnollSapper.Hunting (public inner, a Mob.Hunting) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon, Terrain, Actor = J.Dungeon, J.Terrain, J.Actor
	local Random, GameMath, Ballistica = J.Random, J.GameMath, J.Ballistica
	local GnollGeomancer = J.GnollGeomancer
	local TICK = Actor.TICK
	if not enemyInFOV then
		if Dungeon.level:distance(mob.spawnPos, mob.target) > 3 then
			--don't chase something more than a few tiles out of spawning position
			mob.target = mob.pos
		end
		return Mob.Hunting.act(self, enemyInFOV, justAlerted)
	else
		mob.enemySeen = true

		if
			mob:getPartner() ~= nil
			and Class.isA(mob:getPartner(), Mob)
			and mob:getPartner().alignment ~= mob.alignment
		then
			mob:losePartner()
		end

		if Actor.findById(mob.partnerID) ~= nil and Dungeon.level:distance(mob.pos, mob.enemy.pos) <= 3 then
			local partner = Actor.findById(mob.partnerID)
			if partner.state == partner.SLEEPING then
				partner:notice()
			end
			if mob.enemy ~= partner then
				partner.target = mob.enemy.pos
				partner:aggro(mob.enemy)
			end
		end

		-- abilityCooldown-- <= 0
		local cooldown = mob.abilityCooldown
		mob.abilityCooldown -= 1
		if cooldown <= 0 then
			local enemy = mob.enemy
			local targetNextToBarricade = false
			for _, i in J.PathFinder.NEIGHBOURS8 do
				if
					Dungeon.level.map[enemy.pos + i] == Terrain.BARRICADE
					or Dungeon.level.map[enemy.pos + i] == Terrain.ENTRANCE
				then
					targetNextToBarricade = true
					break
				end
			end

			-- 50/50 to either throw a rock or do rockfall, but never do rockfall twice
			-- unless target is next to a barricade, then always try to throw
			-- unless nothing to throw, then always rockfall
			local aim = GnollGeomancer.prepRockThrowAttack(enemy, mob)
			if aim ~= nil and (targetNextToBarricade or mob.lastAbilityWasRockfall or Random.Int(2) == 0) then
				mob.lastAbilityWasRockfall = false
				mob.throwingRockFromPos = aim.sourcePos
				mob.throwingRockToPos = aim.collisionPos

				local delay = GameMath.gate(TICK, Jm.toInt(math.ceil(enemy:cooldown())), f32(3 * TICK))
				local warnPath = Class.make(Ballistica, aim.sourcePos, aim.collisionPos, Ballistica.STOP_SOLID)
				for _, i in warnPath:subPath(0, warnPath.dist) do
					J.GameScene.targetedCell(i, delay)
				end

				Dungeon.hero:interrupt()
				mob.abilityCooldown = Random.NormalIntRange(4, 6)
				mob:spend(delay)
				return true
			elseif GnollGeomancer.prepRockFallAttack(enemy, mob, 2, true) then
				mob.lastAbilityWasRockfall = true
				Dungeon.hero:interrupt()
				mob:spend(GameMath.gate(TICK, Jm.toInt(math.ceil(enemy:cooldown())), f32(3 * TICK)))
				mob.abilityCooldown = Random.NormalIntRange(4, 6)
				return true
			end
		end

		--does not approach an enemy it can see, but does melee if in range
		if mob:canAttack(mob.enemy) then
			return Mob.Hunting.act(self, enemyInFOV, justAlerted)
		else
			mob:spend(TICK)
			return true
		end
	end
end

-- ---------- GnollSapper.Wandering (public inner, a Mob.Wandering) ----------

function Wandering:randomDestination(): number
	return self.mob.spawnPos
end

local SPAWN_POS = "spawn_pos"
local PARTNER_ID = "partner_id"

local ABILITY_COOLDOWN = "ability_cooldown"
local LAST_ABILITY_WAS_ROCKFALL = "last_ability_was_rockfall"

local ROCK_FROM_POS = "rock_from_pos"
local ROCK_TO_POS = "rock_to_pos"

function GnollSapper:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(PARTNER_ID, self.partnerID)
	bundle:put(SPAWN_POS, self.spawnPos)

	bundle:put(ABILITY_COOLDOWN, self.abilityCooldown)
	bundle:put(LAST_ABILITY_WAS_ROCKFALL, self.lastAbilityWasRockfall)

	bundle:put(ROCK_FROM_POS, self.throwingRockFromPos)
	bundle:put(ROCK_TO_POS, self.throwingRockToPos)
end

function GnollSapper:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.partnerID = bundle:getInt(PARTNER_ID)
	self.spawnPos = bundle:getInt(SPAWN_POS)

	self.abilityCooldown = bundle:getInt(ABILITY_COOLDOWN)
	self.lastAbilityWasRockfall = bundle:getBoolean(LAST_ABILITY_WAS_ROCKFALL)

	self.throwingRockFromPos = bundle:getInt(ROCK_FROM_POS)
	self.throwingRockToPos = bundle:getInt(ROCK_TO_POS)
end

return GnollSapper
