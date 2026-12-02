-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/RipperDemon.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its public inner Hunting is `RipperDemon.Hunting`, holding its mob as `mob`
-- (Mob.luau's header); the leap's anonymous Callback is a function. `leapCooldown` is a float.
-- Checked against the compiled original by tests/spec/halls_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local RipperDemon = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RipperDemon", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RipperDemon$Hunting", Mob.Hunting))
RipperDemon.Hunting = Hunting

function RipperDemon:init()
	Mob.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.RipperSprite

	self.HT = 60
	self.HP = self.HT
	self._defenseSkill = 22
	self.viewDistance = J.Light.DISTANCE

	self.EXP = 9 --for corrupting
	self.maxLvl = -2

	self.HUNTING = Class.make(Hunting, self)

	self.baseSpeed = 1

	self._properties:add(Property.DEMONIC)
	self._properties:add(Property.UNDEAD)

	self.lastEnemyPos = -1

	self.leapPos = -1
	self.leapCooldown = 0
end

function RipperDemon:spawningWeight(): number
	return 0
end

function RipperDemon:damageRoll(): number
	return J.Random.NormalIntRange(15, 25)
end

function RipperDemon:attackSkill(_target: any): number
	return 30
end

function RipperDemon:attackDelay(): number
	return f32(Mob.attackDelay(self) * f32(0.5))
end

function RipperDemon:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 4)
end

local LAST_ENEMY_POS = "last_enemy_pos"
local LEAP_POS = "leap_pos"
local LEAP_CD = "leap_cd"

function RipperDemon:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(LAST_ENEMY_POS, self.lastEnemyPos)
	bundle:put(LEAP_POS, self.leapPos)
	bundle:put(LEAP_CD, self.leapCooldown)
end

function RipperDemon:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.lastEnemyPos = bundle:getInt(LAST_ENEMY_POS)
	self.leapPos = bundle:getInt(LEAP_POS)
	self.leapCooldown = bundle:getFloat(LEAP_CD)
end

function RipperDemon:act(): boolean
	if self.state == self.WANDERING then
		self.leapPos = -1
	end

	local lastState = self.state
	local result = Mob.act(self)
	if self.paralysed <= 0 then
		self.leapCooldown = f32(self.leapCooldown - 1)
	end

	--if state changed from wandering to hunting, we haven't acted yet, don't update.
	if not (lastState == self.WANDERING and self.state == self.HUNTING) then
		if self.enemy ~= nil then
			self.lastEnemyPos = self.enemy.pos
		else
			self.lastEnemyPos = J.Dungeon.hero.pos
		end
	end

	return result
end

-- ---------- RipperDemon.Hunting (public inner, a Mob.Hunting) ----------

-- the leap set up last turn: the original's first branch of Hunting.act
local function leap(mob: any): boolean
	local Dungeon, Actor, Random = J.Dungeon, J.Actor, J.Random
	local Ballistica, PathFinder = J.Ballistica, J.PathFinder
	local level = Dungeon.level

	mob.leapCooldown = Random.NormalIntRange(2, 4)

	if mob.rooted then
		mob.leapPos = -1
		return true
	end

	local b = Class.make(Ballistica, mob.pos, mob.leapPos, bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID))
	mob.leapPos = b.collisionPos

	local leapVictim = Actor.findChar(mob.leapPos)
	local endPos

	--ensure there is somewhere to land after leaping
	if leapVictim ~= nil then
		local bouncepos = -1
		--attempt to bounce in free passable space
		for _, i in PathFinder.NEIGHBOURS8 do
			if
				(
					bouncepos == -1
					or level:trueDistance(mob.pos, mob.leapPos + i) < level:trueDistance(mob.pos, bouncepos)
				)
				and Actor.findChar(mob.leapPos + i) == nil
				and level.passable[mob.leapPos + i]
			then
				bouncepos = mob.leapPos + i
			end
		end
		--try again, allowing a bounce into any non-solid terrain
		if bouncepos == -1 then
			for _, i in PathFinder.NEIGHBOURS8 do
				if
					(
						bouncepos == -1
						or level:trueDistance(mob.pos, mob.leapPos + i) < level:trueDistance(mob.pos, bouncepos)
					)
					and Actor.findChar(mob.leapPos + i) == nil
					and not level.solid[mob.leapPos + i]
				then
					bouncepos = mob.leapPos + i
				end
			end
		end
		--if no valid position, cancel the leap
		if bouncepos == -1 then
			mob.leapPos = -1
			return true
		else
			endPos = bouncepos
		end
	else
		endPos = mob.leapPos
	end

	--do leap
	mob.sprite.visible = level.heroFOV[mob.pos] or level.heroFOV[mob.leapPos] or level.heroFOV[endPos]
	mob.sprite:jump(mob.pos, mob.leapPos, function()
		if leapVictim ~= nil and mob.alignment ~= leapVictim.alignment then
			if J.Char.hit(mob, leapVictim, J.Char.INFINITE_ACCURACY, false) then
				J.Buff.affect(leapVictim, J.Bleeding):set(f32(f32(0.75) * mob:damageRoll()))
				leapVictim.sprite:flash()
				J.Sample.INSTANCE:play(J.Assets.Sounds.HIT)
			else
				leapVictim.sprite:showStatus(J.CharSprite.NEUTRAL, leapVictim:defenseVerb())
				J.Sample.INSTANCE:play(J.Assets.Sounds.MISS)
			end
		end

		if endPos ~= mob.leapPos then
			Actor.add(Class.make(J.Pushing, mob, mob.leapPos, endPos))
		end

		mob.pos = endPos
		mob.leapPos = -1
		mob.sprite:idle()
		J.Dungeon.level:occupyCell(mob)
		mob:next()
	end)
	return false
end

--FIXME a LOT of copypasta here =S
function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon, Actor = J.Dungeon, J.Actor
	local Ballistica, PathFinder = J.Ballistica, J.PathFinder
	local level = Dungeon.level

	if mob.leapPos ~= -1 then
		return leap(mob)
	end

	mob.enemySeen = enemyInFOV
	if enemyInFOV and not mob:isCharmedBy(mob.enemy) and mob:canAttack(mob.enemy) then
		mob.recentlyAttackedBy:clear()
		mob.target = mob.enemy.pos
		return mob:doAttack(mob.enemy)
	else
		--if we cannot attack our target, but were hit by something else that
		-- is visible and attackable or closer, swap targets
		if self:handleRecentAttackers() then
			return self:act(true, justAlerted)
		end

		if enemyInFOV then
			mob.target = mob.enemy.pos
		elseif mob.enemy == nil then
			mob.sprite:showLost()
			mob.state = mob.WANDERING
			mob.target = mob.WANDERING:randomDestination()
			mob:spend(Actor.TICK)
			return true
		end

		if mob.leapCooldown <= 0 and enemyInFOV and not mob.rooted and level:distance(mob.pos, mob.enemy.pos) >= 3 then
			local enemy = mob.enemy
			local CIRCLE8 = PathFinder.CIRCLE8
			local targetPos = enemy.pos
			if mob.lastEnemyPos ~= enemy.pos then
				local closestIdx = 0
				for i = 1, CIRCLE8.length - 1 do
					if
						level:trueDistance(mob.lastEnemyPos, enemy.pos + CIRCLE8[i])
						< level:trueDistance(mob.lastEnemyPos, enemy.pos + CIRCLE8[closestIdx])
					then
						closestIdx = i
					end
				end
				targetPos = enemy.pos + CIRCLE8[(closestIdx + 4) % 8]
			end

			local stop = bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID)
			local b = Class.make(Ballistica, mob.pos, targetPos, stop)
			--try aiming directly at hero if aiming near them doesn't work
			if b.collisionPos ~= targetPos and targetPos ~= enemy.pos then
				targetPos = enemy.pos
				b = Class.make(Ballistica, mob.pos, targetPos, stop)
			end
			if b.collisionPos == targetPos then
				--get ready to leap
				mob.leapPos = targetPos
				--don't want to overly punish players with slow move or attack speed
				local delay =
					J.GameMath.gate(mob:attackDelay(), math.ceil(enemy:cooldown()), f32(3 * mob:attackDelay()))
				mob:spend(delay)
				if level.heroFOV[mob.pos] or level.heroFOV[mob.leapPos] then
					J.GLog.w(J.Messages.get(mob, "leap"))
					J.GameScene.targetedCell(mob.leapPos, delay)
					mob.sprite:leapPrep(mob.leapPos)
					Dungeon.hero:interrupt()
				end
				return true
			end
		end

		local oldPos = mob.pos
		if mob.target ~= -1 and mob:getCloser(mob.target) then
			mob:spend(f32(1 / mob:speed()))
			return mob:moveSprite(oldPos, mob.pos)
		else
			mob:spend(Actor.TICK)
			if not enemyInFOV then
				mob.sprite:showLost()
				mob.state = mob.WANDERING
				mob.target = Dungeon.level:randomDestination(mob)
			end
			return true
		end
	end
end

return RipperDemon
