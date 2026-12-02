-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Mob.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The base of every enemy and NPC. Java's fields `defenseSkill` and `lootChance` share their names
-- with methods, so the fields are `_defenseSkill` and `_lootChance` (docs/PORTING.md section 3).
-- The method `sprite()` shares its name with Char's field `sprite`, which every class reads, so
-- the method is `sprite_()` (docs/PORTING.md section 9).
--
-- The AI states are non-static inner classes in the original (Sleeping, Wandering, Hunting,
-- Investigating, Fleeing, Passive and the stealth-gameplay ones): here they are classes nested in
-- Mob (`Mob.Sleeping`), marked with Class.inner, whose objects hold their mob (Java's Mob.this) as
-- `mob`. Each mob makes its own, as Java does, and a subclass swaps one in its init. States are
-- compared by identity and saved by their TAG, as in the original.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Char = J.Char
local Mob = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob", Char)

local Alignment = Char.Alignment
local Property = Char.Property

-- ---------------- the AI states ----------------

local AiState = Class.interface("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob$AiState")
Mob.AiState = AiState

-- an inner state class of Mob, extending `super` if given
local function stateClass(name: string, super: any?): any
	local cls = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Mob$" .. name, super))
	if super == nil then
		Class.implements(cls, AiState)
	end
	return cls
end

local Sleeping = stateClass("Sleeping")
local Wandering = stateClass("Wandering")
local Hunting = stateClass("Hunting")
local Investigating = stateClass("Investigating", Wandering)
local Fleeing = stateClass("Fleeing")
local Passive = stateClass("Passive")
local StealthGameplayInvestigating = stateClass("StealthGameplayInvestigating", Investigating)
local StealthGameplayWandering = stateClass("StealthGameplayWandering", Wandering)
local StealthGameplaySleeping = stateClass("StealthGameplaySleeping", Sleeping)
Mob.Sleeping = Sleeping
Mob.Wandering = Wandering
Mob.Hunting = Hunting
Mob.Investigating = Investigating
Mob.Fleeing = Fleeing
Mob.Passive = Passive
Mob.StealthGameplayInvestigating = StealthGameplayInvestigating
Mob.StealthGameplayWandering = StealthGameplayWandering
Mob.StealthGameplaySleeping = StealthGameplaySleeping

-- ---------------- statics ----------------

Mob.TIME_TO_WAKE_UP = 1

local STATE = "state"
local SEEN = "seen"
local TARGET = "target"
local MAX_LVL = "max_lvl"

local ENEMY_ID = "enemy_id"

local SWARM_TIME = "swarm_time"

--for stealth gameplay
local USING_STEALTH = "using_stealth"
local INVEST_TURNS = "invest_turns"
local WANDER_POSITIONS = "wander_positions"
local WANDER_POS_IDX = "wander_pos_idx"

local heldAllies: any = nil

function Mob.__clinit()
	heldAllies = Class.make(J.ArrayList)
end

-- ---------------- instance ----------------

function Mob:init()
	Char.init(self)
	self._actPriority = J.Actor.MOB_PRIO

	self.alignment = Alignment.ENEMY

	self.SLEEPING = Class.make(Sleeping, self)
	self.HUNTING = Class.make(Hunting, self)
	self.INVESTIGATING = Class.make(Investigating, self)
	self.WANDERING = Class.make(Wandering, self)
	self.FLEEING = Class.make(Fleeing, self)
	self.PASSIVE = Class.make(Passive, self)
	self.state = self.SLEEPING

	self.spriteClass = nil

	self.target = -1

	self._defenseSkill = 0

	self.EXP = 1
	self.maxLvl = J.Hero.MAX_LEVEL - 1

	self.enemy = nil
	self.enemyID = -1 --used for save/restore
	self.enemySeen = false
	self.alerted = false

	self.firstAdded = true

	self.timeSeenAt = Jm.FLOAT_MAX

	--FIXME this is sort of a band-aid correction for allies needing more intelligent behaviour
	self.intelligentAlly = false

	self.movementShadow = nil
	self.shadowFade = nil

	--we keep a list of characters we were recently hit by, so we can switch targets if needed
	self.recentlyAttackedBy = Class.make(J.ArrayList)

	self.loot = nil
	self._lootChance = 0

	self.usingStealthGamePlay = false
	--detection chance is lower on the first turn of investigating
	self.investigatingTurns = 0
	--in stealth gameplay mobs wander to more consistent pre-determined locations
	self.wanderPosIdx = 0
	self.wanderPositions = nil
end

function Mob:onAdd()
	if self.firstAdded then
		--modify health for ascension challenge if applicable, only on first add
		local percent = f32(self.HP / self.HT)
		self.HT = Jm.round(f32(self.HT * J.AscensionChallenge.statModifier(self)))
		self.HP = Jm.round(f32(self.HT * percent))
		self.firstAdded = false
	end
end

function Mob:storeInBundle(bundle: any)
	Char.storeInBundle(self, bundle)

	if self.state == self.SLEEPING then
		bundle:put(STATE, Sleeping.TAG)
	elseif self.state == self.WANDERING then
		bundle:put(STATE, Wandering.TAG)
	elseif self.state == self.INVESTIGATING then
		bundle:put(STATE, Investigating.TAG)
	elseif self.state == self.HUNTING then
		bundle:put(STATE, Hunting.TAG)
	elseif self.state == self.FLEEING then
		bundle:put(STATE, Fleeing.TAG)
	elseif self.state == self.PASSIVE then
		bundle:put(STATE, Passive.TAG)
	end
	bundle:put(SEEN, self.enemySeen)
	bundle:put(TARGET, self.target)
	bundle:put(MAX_LVL, self.maxLvl)

	if self.enemy ~= nil then
		bundle:put(ENEMY_ID, self.enemy:id())
	end

	bundle:put(SWARM_TIME, self.timeSeenAt)

	bundle:put(USING_STEALTH, self.usingStealthGamePlay)
	if self.usingStealthGamePlay then
		bundle:put(INVEST_TURNS, self.investigatingTurns)
		if self.wanderPositions ~= nil then
			bundle:put(WANDER_POSITIONS, self.wanderPositions)
			bundle:put(WANDER_POS_IDX, self.wanderPosIdx)
		end
	end
end

function Mob:restoreFromBundle(bundle: any)
	Char.restoreFromBundle(self, bundle)

	if bundle:getBoolean(USING_STEALTH) then
		self:activateSteathGameplayBehaviour()

		self.investigatingTurns = bundle:getInt(INVEST_TURNS)
		if bundle:contains(WANDER_POSITIONS) then
			self.wanderPositions = bundle:getIntArray(WANDER_POSITIONS)
			self.wanderPosIdx = bundle:getInt(WANDER_POS_IDX)
		end
	end

	local state = bundle:getString(STATE)
	if state == Sleeping.TAG then
		self.state = self.SLEEPING
	elseif state == Wandering.TAG then
		self.state = self.WANDERING
	elseif state == Investigating.TAG then
		self.state = self.INVESTIGATING
	elseif state == Hunting.TAG then
		self.state = self.HUNTING
	elseif state == Fleeing.TAG then
		self.state = self.FLEEING
	elseif state == Passive.TAG then
		self.state = self.PASSIVE
	end

	self.enemySeen = bundle:getBoolean(SEEN)

	self.target = bundle:getInt(TARGET)

	self.maxLvl = bundle:getInt(MAX_LVL)

	if bundle:contains(ENEMY_ID) then
		self.enemyID = bundle:getInt(ENEMY_ID)
	end

	self.timeSeenAt = bundle:getFloat(SWARM_TIME)

	--no need to actually save this, must be false
	self.firstAdded = false
end

--mobs need to remember their targets after every actor is added
function Mob:restoreEnemy()
	if self.enemyID ~= -1 and self.enemy == nil then
		self.enemy = J.Actor.findById(self.enemyID)
	end
end

function Mob:sprite_(): any
	return J.Reflection.newInstance(self.spriteClass)
end

function Mob:act(): boolean
	local Dungeon = J.Dungeon
	Char.act(self)

	local justAlerted = self.alerted
	self.alerted = false

	if justAlerted then
		self.sprite:showAlert()
	else
		self.sprite:hideAlert()
		self.sprite:hideLost()
		self.sprite:hideInvestigate()
	end

	if self.paralysed > 0 then
		self.enemySeen = false
		self:processSwarmIntel(false)
		self:spend(J.Actor.TICK)
		return true
	end

	if self:buff(J.Terror) ~= nil or self:buff(J.Dread) ~= nil then
		self.state = self.FLEEING
	end

	self.enemy = self:chooseEnemy()

	local enemy = self.enemy
	local enemyInFOV = enemy ~= nil and enemy:isAlive() and self.fieldOfView[enemy.pos] and enemy.invisible <= 0

	--prevents action, but still updates enemy seen status
	if self:buff(J.Feint.AfterImage.FeintConfusion) ~= nil then
		self.enemySeen = enemyInFOV
		self:spend(J.Actor.TICK)
		return true
	end

	local curState = self.state
	local result = self.state:act(enemyInFOV, justAlerted)

	--if we just swapped into hunting, this gets processed again
	self:processSwarmIntel(enemyInFOV and self.state == curState)

	--for updating hero FOV
	if self:buff(J.PowerOfMany.PowerBuff) ~= nil then
		Dungeon.level:updateFieldOfView(self, self.fieldOfView)
		J.GameScene.updateFog(self.pos, self.viewDistance + math.ceil(self:speed()))
	end

	return result
end

function Mob:processSwarmIntel(enemyInFOV: boolean)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	if
		self.alignment == Alignment.ENEMY
		and self.state == self.HUNTING
		and Dungeon.isChallenged(J.Challenges.SWARM_INTELLIGENCE)
		and enemyInFOV
		and self.enemy ~= nil
		and self.enemy.alignment == Alignment.ALLY
	then
		if self.timeSeenAt >= Actor.now() then
			self.timeSeenAt = f32(Actor.now() - 1) --starts at 2
		end

		local range = self:swarmAlertRange()
		for _, mob in Dungeon.level.mobs do
			if
				mob.alignment == Alignment.ENEMY
				and mob.paralysed <= 0
				and Dungeon.level:distance(self.pos, mob.pos) <= range
				and mob.state ~= mob.HUNTING
			then
				mob:beckon(self.enemy.pos)
			end
		end
		J.Buff.affect(Dungeon.hero, J.SwarmIntelTracker)
	else
		self.timeSeenAt = Jm.FLOAT_MAX
	end
end

function Mob:swarmAlertRange(): number
	local range = 2 * Jm.toInt(math.max(f32(J.Actor.now() - self.timeSeenAt), 0))
	return Jm.toInt(J.GameMath.gate(0, range, 12))
end

function Mob:fixTime(decrement: number)
	if self:swarmAlertRange() > 0 then
		self.timeSeenAt = f32(self.timeSeenAt - decrement)
	end
	Char.fixTime(self, decrement)
end

function Mob:chooseEnemy(): any
	local Dungeon = J.Dungeon
	local Actor = J.Actor

	local dread = self:buff(J.Dread)
	if dread ~= nil then
		local source = Actor.findById(dread.object)
		if source ~= nil then
			return source
		end
	end

	local terror = self:buff(J.Terror)
	if terror ~= nil then
		local source = Actor.findById(terror.object)
		if source ~= nil then
			return source
		end
	end

	local Amok = J.Amok
	local Aggression = J.StoneOfAggression.Aggression

	--if we are an alert enemy, auto-hunt a target that is affected by aggression, even another enemy
	if
		(self.alignment == Alignment.ENEMY or self:buff(Amok) ~= nil)
		and self.state ~= self.PASSIVE
		and self.state ~= self.SLEEPING
	then
		if self.enemy ~= nil and self.enemy:buff(Aggression) ~= nil then
			self.state = self.HUNTING
			return self.enemy
		end
		for _, ch in Actor.chars() do
			if ch ~= self and self.fieldOfView[ch.pos] and ch:buff(Aggression) ~= nil then
				self.state = self.HUNTING
				return ch
			end
		end
	end

	local enemy = self.enemy

	--find a new enemy if..
	local newEnemy = false
	--we have no enemy, or the current one is dead/missing
	-- selene: allow(if_same_then_else)
	if enemy == nil or not enemy:isAlive() or not Actor.chars():contains(enemy) or self.state == self.WANDERING then
		newEnemy = true
	--We are amoked and current enemy is the hero
	elseif self:buff(Amok) ~= nil and enemy == Dungeon.hero then
		newEnemy = true
	--We are charmed and current enemy is what charmed us
	elseif self:buff(J.Charm) ~= nil and self:buff(J.Charm).object == enemy:id() then
		newEnemy = true
	end

	--additionally, if we are an ally, find a new enemy if...
	if not newEnemy and self.alignment == Alignment.ALLY then
		--current enemy is also an ally
		-- selene: allow(if_same_then_else)
		if enemy.alignment == Alignment.ALLY then
			newEnemy = true
		--current enemy is invulnerable
		elseif enemy:isInvulnerable(Class.of(self)) then
			newEnemy = true
		end
	end

	if newEnemy then
		local enemies = Class.make(J.HashSet)

		--if we are amoked...
		if self:buff(Amok) ~= nil then
			--try to find an enemy mob to attack first.
			for _, mob in Dungeon.level.mobs do
				if
					mob.alignment == Alignment.ENEMY
					and mob ~= self
					and self.fieldOfView[mob.pos]
					and mob.invisible <= 0
				then
					enemies:add(mob)
				end
			end

			if enemies:isEmpty() then
				--try to find ally mobs to attack second.
				for _, mob in Dungeon.level.mobs do
					if
						mob.alignment == Alignment.ALLY
						and mob ~= self
						and self.fieldOfView[mob.pos]
						and mob.invisible <= 0
					then
						enemies:add(mob)
					end
				end

				if enemies:isEmpty() then
					--try to find the hero third
					if self.fieldOfView[Dungeon.hero.pos] and Dungeon.hero.invisible <= 0 then
						enemies:add(Dungeon.hero)
					end
				end
			end

		--if we are an ally...
		elseif self.alignment == Alignment.ALLY then
			--look for hostile mobs to attack
			for _, mob in Dungeon.level.mobs do
				if
					mob.alignment == Alignment.ENEMY
					and self.fieldOfView[mob.pos]
					and mob.invisible <= 0
					and not mob:isInvulnerable(Class.of(self))
				then
					--do not target passive mobs
					--intelligent allies also don't target mobs which are wandering or asleep
					if
						mob.state ~= mob.PASSIVE
						and (not self.intelligentAlly or (mob.state ~= mob.SLEEPING and mob.state ~= mob.WANDERING))
					then
						enemies:add(mob)
					end
				end
			end

		--if we are an enemy...
		elseif self.alignment == Alignment.ENEMY then
			--look for ally mobs to attack
			for _, mob in Dungeon.level.mobs do
				if mob.alignment == Alignment.ALLY and self.fieldOfView[mob.pos] and mob.invisible <= 0 then
					enemies:add(mob)
				end
			end

			--and look for the hero
			if self.fieldOfView[Dungeon.hero.pos] and Dungeon.hero.invisible <= 0 then
				enemies:add(Dungeon.hero)
			end
		end

		--do not target anything that's charming us
		local charm = self:buff(J.Charm)
		if charm ~= nil then
			local source = Actor.findById(charm.object)
			if source ~= nil and enemies:contains(source) and enemies:size() > 1 then
				enemies:remove(source)
			end
		end

		--neutral characters in particular do not choose enemies.
		if enemies:isEmpty() then
			return nil
		else
			--go after the closest potential enemy, preferring enemies that can be reached/attacked, and the hero if two are equidistant
			local PathFinder = J.PathFinder
			PathFinder.buildDistanceMap(
				self.pos,
				Dungeon.findPassable(self, Dungeon.level.passable, self.fieldOfView, true)
			)
			local closest = nil
			local closestDist = Jm.INT_MAX

			for _, curr in enemies do
				local currDist = Jm.INT_MAX
				--we aren't trying to move into the target, just toward them
				for _, i in PathFinder.NEIGHBOURS8 do
					if PathFinder.distance[curr.pos + i] < currDist then
						currDist = PathFinder.distance[curr.pos + i]
					end
				end
				-- selene: allow(if_same_then_else)
				if closest == nil then
					closest = curr
					closestDist = currDist
				elseif self:canAttack(closest) and not self:canAttack(curr) then
					continue
				elseif (self:canAttack(curr) and not self:canAttack(closest)) or (currDist < closestDist) then
					closest = curr
				elseif
					curr == Dungeon.hero and (currDist == closestDist)
					or (self:canAttack(curr) and self:canAttack(closest))
				then
					closest = curr
				end
			end
			--if we were going to target the hero, but an afterimage exists, target that instead
			if closest == Dungeon.hero then
				for _, ch in enemies do
					if Class.isA(ch, J.Feint.AfterImage) then
						closest = ch
						break
					end
				end
			end

			return closest
		end
	else
		return enemy
	end
end

-- add(Buff): Char's, then the state the buff puts the mob in
function Mob:add(buff: any): boolean
	if Char.add(self, buff) then
		if Class.isA(buff, J.Amok) or Class.isA(buff, J.AllyBuff) then
			self.state = self.HUNTING
		elseif Class.isA(buff, J.Terror) or Class.isA(buff, J.Dread) then
			self.state = self.FLEEING
		elseif Class.isA(buff, J.Sleep) then
			self.state = self.SLEEPING
			self:postpone(J.Sleep.SWS)
		end
		return true
	end
	return false
end

-- remove(Buff); remove(Class) is Char's, which removes each buff through this one
function Mob:remove(x: any): boolean?
	if rawget(x, "__fullName") ~= nil then
		return Char.remove(self, x)
	end
	local buff = x
	if Char.remove(self, buff) then
		if
			self.state == self.FLEEING
			and (
				(Class.isA(buff, J.Terror) and self:buff(J.Dread) == nil)
				or (Class.isA(buff, J.Dread) and self:buff(J.Terror) == nil)
			)
		then
			if self.enemySeen then
				self.sprite:showStatus(J.CharSprite.WARNING, J.Messages.get(self, "rage"))
				self.state = self.HUNTING
			else
				self.state = self.WANDERING
			end
		end
		return true
	end
	return false
end

function Mob:canAttack(enemy: any): boolean
	if J.Dungeon.level:adjacent(self.pos, enemy.pos) then
		return true
	end
	for _, buff in self:buffs(J.ChampionEnemy) do
		if buff:canAttackWithExtraReach(enemy) then
			return true
		end
	end
	return false
end

function Mob:cellIsPathable(cell: number): boolean
	local level = J.Dungeon.level
	if not level.passable[cell] then
		if self.flying or self:buff(J.Amok) ~= nil then
			if not level.avoid[cell] then
				return false
			end
		else
			return false
		end
	end
	if Char.hasProp(self, Property.LARGE) and not level.openSpace[cell] then
		return false
	end
	if J.Actor.findChar(cell) ~= nil then
		return false
	end

	return true
end

function Mob:getCloser(target: number): boolean
	local Dungeon = J.Dungeon
	local level = Dungeon.level

	if self.rooted or target == self.pos or not level:insideMap(target) then
		return false
	end

	local step = -1

	if level:adjacent(self.pos, target) then
		self.path = nil

		if self:cellIsPathable(target) then
			step = target
		end
	else
		local newPath = false
		local longFactor = if self.state == self.WANDERING then 2 else f32(1.33)
		local path = self.path
		--scrap the current path if it's empty, no longer connects to the current location
		--or if it's quite inefficient and checking again may result in a much better path
		--mobs are much more tolerant of inefficient paths if wandering
		if
			path == nil
			or path:isEmpty()
			or not level:adjacent(self.pos, path:getFirst())
			or path:size() > f32(longFactor * level:distance(self.pos, target))
		then
			newPath = true
		elseif path:getLast() ~= target then
			--if the new target is adjacent to the end of the path, adjust for that
			--rather than scrapping the whole path.
			if level:adjacent(target, path:getLast()) then
				local last = path:removeLast()

				if path:isEmpty() then
					--shorten for a closer one
					if level:adjacent(target, self.pos) then
						path:add(target)
					--extend the path for a further target
					else
						path:add(last)
						path:add(target)
					end
				else
					--if the new target is simply 1 earlier in the path shorten the path
					-- selene: allow(empty_if)
					if path:getLast() == target then
						-- nothing to do
						--if the new target is closer/same, need to modify end of path
					elseif level:adjacent(target, path:getLast()) then
						path:add(target)
					--if the new target is further away, need to extend the path
					else
						path:add(last)
						path:add(target)
					end
				end
			else
				newPath = true
			end
		end

		--checks if the next cell along the current path can be stepped into
		if not newPath then
			local nextCell = path:removeFirst()
			if not self:cellIsPathable(nextCell) then
				newPath = true
				--If the next cell on the path can't be moved into, see if there is another cell that could replace it
				if not path:isEmpty() then
					for _, i in J.PathFinder.NEIGHBOURS8 do
						if level:adjacent(self.pos, nextCell + i) and level:adjacent(nextCell + i, path:getFirst()) then
							if self:cellIsPathable(nextCell + i) then
								path:addFirst(nextCell + i)
								newPath = false
								break
							end
						end
					end
				end
			else
				path:addFirst(nextCell)
			end
		end

		--generate a new path
		if newPath then
			--If we aren't hunting, always take a full path
			local full = Dungeon.findPath(self, target, level.passable, self.fieldOfView, true)
			if self.state ~= self.HUNTING and self.state ~= self.INVESTIGATING then
				self.path = full
			else
				--otherwise, check if other characters are forcing us to take a very slow route
				-- and don't try to go around them yet in response, basically assume their blockage is temporary
				local ignoreChars = Dungeon.findPath(self, target, level.passable, self.fieldOfView, false)
				if ignoreChars ~= nil and (full == nil or full:size() > 2 * ignoreChars:size()) then
					--check if first cell of shorter path is valid. If it is, use new shorter path. Otherwise do nothing and wait.
					self.path = ignoreChars
					if not self:cellIsPathable(ignoreChars:getFirst()) then
						return false
					end
				else
					self.path = full
				end
			end
		end

		if self.path ~= nil then
			step = self.path:removeFirst()
		else
			return false
		end
	end
	if step ~= -1 then
		self:move(step)
		return true
	else
		return false
	end
end

function Mob:getFurther(target: number): boolean
	if self.rooted or target == self.pos then
		return false
	end

	local Dungeon = J.Dungeon
	local step = Dungeon.flee(self, target, Dungeon.level.passable, self.fieldOfView, true)
	if step ~= -1 then
		self:move(step)
		return true
	else
		return false
	end
end

-- move(step), final in the original, is move(step, true) (docs/PORTING.md section 9)
function Mob:move(step: number, travelling: boolean?)
	if travelling == nil then
		self:move(step, true)
		return
	end
	local Dungeon = J.Dungeon
	local from = self.pos
	Char.move(self, step, travelling)
	if
		self.usingStealthGamePlay
		and travelling
		and self.sprite ~= nil
		and not self.sprite.visible
		and Dungeon.level:distance(self.pos, Dungeon.hero.pos) <= 6
	then
		local level = Dungeon.level
		if not level.visited[self.pos] and not level.mapped[self.pos] then
			--also reveal this cell in the fog of war if it's within a 6 tile path
			local PathFinder = J.PathFinder
			PathFinder.buildDistanceMap(Dungeon.hero.pos, level.passable, 6)
			if PathFinder.distance[self.pos] ~= Jm.INT_MAX then
				level.visited[self.pos] = true
				J.GameScene.updateFog(self.pos, 1)
			end
		end
		--if we don't have a shadow, or it was removed from the scene (e.g. from scene reset)
		if self.movementShadow == nil or self.movementShadow.parent == nil then
			self.movementShadow = self:sprite_()
			self.sprite.parent:add(self.movementShadow)
		end
		local shadow = self.movementShadow
		shadow:point(J.DungeonTilemap.raisedTileCenterToWorld(from))
		shadow.x = f32(shadow.x - f32(shadow:width() / 2))
		shadow.y = f32(shadow.y - f32(shadow:height() / 2))
		shadow:move(from, self.pos)
		shadow:alpha(self.sprite:alpha())
		if self.shadowFade == nil then
			local mob = self
			local AlphaTweener = J.AlphaTweener
			local fade = Class.make(AlphaTweener, shadow, 0, 1)
			fade.updateValues = function(tw: any, progress: number)
				if mob.sprite.visible then
					progress = 1
					tw.elapsed = progress
				end
				progress = f32(progress ^ 2) --alpha fades slowly then quickly
				AlphaTweener.updateValues(tw, progress)
			end
			fade.onComplete = function(_tw: any)
				mob.shadowFade = nil
			end
			self.shadowFade = fade
			self.sprite.parent:add(fade)
		else
			self.shadowFade.elapsed = 0
		end
	end
end

function Mob:updateSpriteState()
	Char.updateSpriteState(self)
	local hero = J.Dungeon.hero
	if hero:buff(J.TimekeepersHourglass.timeFreeze) ~= nil or hero:buff(J.Swiftthistle.TimeBubble) ~= nil then
		self.sprite:add(J.CharSprite.State.PARALYSED)
	end
end

function Mob:attackDelay(): number
	local delay = 1
	if self:buff(J.Adrenaline) ~= nil then
		delay = f32(delay / f32(1.5))
	end
	return delay
end

function Mob:doAttack(enemy: any): boolean
	if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
		self.sprite:attack(enemy.pos)
		return false
	else
		self:attack(enemy)
		J.Invisibility.dispel(self)
		self:spend(self:attackDelay())
		return true
	end
end

function Mob:onAttackComplete()
	self:attack(self.enemy)
	J.Invisibility.dispel(self)
	self:spend(self:attackDelay())
	Char.onAttackComplete(self)
end

function Mob:defenseSkill(enemy: any): number
	local Dungeon = J.Dungeon
	if self:buff(J.GuidingLight.Illuminated) ~= nil and Dungeon.hero.heroClass == J.HeroClass.CLERIC then
		--if the attacker is the cleric, they must be using a weapon they have the str for
		if Class.isA(enemy, J.Hero) then
			local h = enemy
			if
				not Class.isA(h.belongings:attackingWeapon(), J.Weapon)
				or h.belongings:attackingWeapon():STRReq() <= h:STR()
			then
				return 0
			end
		else
			return 0
		end
	end

	if
		not self:surprisedBy(enemy)
		and self.paralysed == 0
		and not (self.alignment == Alignment.ALLY and enemy == Dungeon.hero)
	then
		return self._defenseSkill
	else
		return 0
	end
end

function Mob:defenseProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	local Statistics = J.Statistics
	local Badges = J.Badges

	if Class.isA(enemy, J.Hero) and Class.isA(enemy.belongings:attackingWeapon(), J.MissileWeapon) then
		Statistics.thrownAttacks += 1
		Badges.validateHuntressUnlock()
	end

	if self:surprisedBy(enemy) then
		Statistics.sneakAttacks += 1
		Badges.validateRogueUnlock()
		--TODO this is somewhat messy, it would be nicer to not have to manually handle delays here
		-- playing the strong hit sound might work best as another property of weapon?
		if
			Class.isA(Dungeon.hero.belongings:attackingWeapon(), J.SpiritBow.SpiritArrow)
			or Class.isA(Dungeon.hero.belongings:attackingWeapon(), J.Dart)
		then
			J.Sample.INSTANCE:playDelayed(J.Assets.Sounds.HIT_STRONG, f32(0.125))
		else
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end
		if enemy:buff(J.Preparation) ~= nil then
			J.Wound.hit(self)
		else
			J.Surprise.hit(self)
		end
	end

	--if attacked by something else than current target, and that thing is closer, switch targets
	--or if attacked by target, simply update target position
	if self.state ~= self.FLEEING then
		if self.state ~= self.HUNTING then
			self.alerted = true
			self:aggro(enemy)
			self.target = enemy.pos
		else
			self.recentlyAttackedBy:add(enemy)
		end
	end

	if self:buff(J.SoulMark) ~= nil then
		local hero = Dungeon.hero
		local restoration = math.min(damage, self.HP + self:shielding())

		--physical damage that doesn't come from the hero is less effective
		if enemy ~= hero then
			restoration =
				Jm.round(f32(f32(f32(restoration * f32(0.4)) * hero:pointsInTalent(J.Talent.SOUL_SIPHON)) / f32(3)))
		end
		if restoration > 0 then
			J.Buff
				.affect(hero, J.Hunger)
				:affectHunger(f32(f32(restoration * hero:pointsInTalent(J.Talent.SOUL_EATER)) / f32(3)))

			if hero.HP < hero.HT then
				local heal = math.ceil(f32(restoration * f32(0.4)))
				hero.HP = math.min(hero.HT, hero.HP + heal)
				hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(heal), J.FloatingText.HEALING)
			end
		end
	end

	return Char.defenseProc(self, enemy, damage)
end

function Mob:speed(): number
	return f32(Char.speed(self) * J.AscensionChallenge.enemySpeedModifier(self))
end

-- surprisedBy(enemy), final in the original, is surprisedBy(enemy, true)
function Mob:surprisedBy(enemy: any, attacking: boolean?): boolean
	if attacking == nil then
		attacking = true
	end
	local Dungeon = J.Dungeon
	local fov = self.fieldOfView
	return enemy == Dungeon.hero
		and (enemy.invisible > 0 or not self.enemySeen or (fov ~= nil and fov.length == Dungeon.level:length() and not fov[enemy.pos]))
		and (not attacking or enemy:canSurpriseAttack())
end

--whether the hero should interact with the mob (true) or attack it (false)
function Mob:heroShouldInteract(): boolean
	return self.alignment ~= Alignment.ENEMY and self:buff(J.Amok) == nil
end

function Mob:aggro(ch: any)
	self.enemy = ch
	if self.state ~= self.PASSIVE then
		self.state = self.HUNTING
	end
end

function Mob:clearEnemy()
	self.enemy = nil
	self.enemySeen = false
	if self.state == self.HUNTING then
		self.state = self.WANDERING
	end
end

function Mob:isTargeting(ch: any): boolean
	return self.enemy == ch
end

-- whether `src` is one of the hero's own damage sources the original assumes in damage()
local function fromHero(src: any): boolean
	return Class.isA(src, J.Wand) or Class.isA(src, J.ClericSpell) or Class.isA(src, J.ArmorAbility)
end

function Mob:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	if not self:isInvulnerable(Class.of(src)) then
		if self.state == self.SLEEPING then
			self.state = self.WANDERING
		end
		if not Class.isA(src, J.Corruption) and self.state ~= self.FLEEING then
			if self.state ~= self.HUNTING then
				self.alerted = true
				--assume the hero is hitting us in these common cases
				if fromHero(src) then
					self:aggro(Dungeon.hero)
					self.target = Dungeon.hero.pos
				end
			else
				if fromHero(src) then
					self.recentlyAttackedBy:add(Dungeon.hero)
				end
			end
		end
	end

	Char.damage(self, dmg, src)
end

function Mob:destroy()
	local Dungeon = J.Dungeon
	Char.destroy(self)

	Dungeon.level.mobs:remove(self)

	local hero = Dungeon.hero
	if hero:buff(J.MindVision) ~= nil then
		Dungeon.observe()
		J.GameScene.updateFog(self.pos, 2)
	end

	if hero:isAlive() then
		if self.alignment == Alignment.ENEMY then
			local Statistics = J.Statistics
			Statistics.enemiesSlain += 1
			J.Badges.validateMonstersSlain()
			Statistics.qualifiedForNoKilling = false
			J.Bestiary.setSeen(Class.of(self))
			J.Bestiary.countEncounter(Class.of(self))

			J.AscensionChallenge.processEnemyKill(self)

			local exp = if hero.lvl <= self.maxLvl then self.EXP else 0

			--during ascent, under-levelled enemies grant 10 xp each until level 30
			-- after this enemy kills which reduce the amulet curse still grant 10 effective xp
			-- for the purposes of on-exp effects, see AscensionChallenge.processEnemyKill
			if
				hero:buff(J.AscensionChallenge) ~= nil
				and exp == 0
				and self.maxLvl > 0
				and self.EXP > 0
				and hero.lvl < J.Hero.MAX_LEVEL
			then
				exp = Jm.round(f32(10 * self:spawningWeight()))
			end

			if exp > 0 then
				hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(exp), J.FloatingText.EXPERIENCE)
			end
			hero:earnExp(exp, Class.of(self))
			--in the vault level we manually progress ring IDing. 5 enemies defeated to an ID
			if exp == 0 and Class.isA(Dungeon.level, J.VaultLevel) then
				local ring = hero.belongings:ring()
				if ring ~= nil then
					ring:onHeroGainExp(f32(0.2), hero)
				end
				local misc = hero.belongings:misc()
				if Class.isA(misc, J.Ring) then
					misc:onHeroGainExp(f32(0.2), hero)
				end
			end

			if hero.subClass == J.HeroSubClass.MONK then
				J.Buff.affect(hero, J.MonkEnergy):gainEnergy(self)
			end
		end
	end
end

function Mob:die(cause: any)
	local Dungeon = J.Dungeon
	local Random = J.Random
	local hero = Dungeon.hero

	if cause == J.Chasm then
		--50% chance to round up, 50% to round down
		if self.EXP % 2 == 1 then
			self.EXP += Random.Int(2)
		end
		self.EXP = self.EXP // 2
	end

	if self.alignment == Alignment.ENEMY then
		if self:buff(J.Trap.HazardAssistTracker) ~= nil then
			J.Statistics.hazardAssistedKills += 1
			J.Badges.validateHazardAssists()
		end

		self:rollToDropLoot()

		if cause == hero or Class.isA(cause, J.Weapon) or Class.isA(cause, J.Weapon.Enchantment) then
			if
				hero:hasTalent(J.Talent.LETHAL_MOMENTUM)
				and Random.Float() < f32(f32(0.34) + f32(f32(0.33) * hero:pointsInTalent(J.Talent.LETHAL_MOMENTUM)))
			then
				J.Buff.affect(hero, J.Talent.LethalMomentumTracker, 0)
			end
			if
				hero.heroClass ~= J.HeroClass.DUELIST
				and hero:hasTalent(J.Talent.LETHAL_HASTE)
				and hero:buff(J.Talent.LethalHasteCooldown) == nil
			then
				J.Buff.affect(hero, J.Talent.LethalHasteCooldown, 100)
				J.Buff.affect(hero, J.GreaterHaste):set(2 + 2 * hero:pointsInTalent(J.Talent.LETHAL_HASTE))
			end
		end
	end

	if hero:isAlive() and not Dungeon.level.heroFOV[self.pos] then
		J.GLog.i(J.Messages.get(self, "died"))
	end

	local soulMarked = self:buff(J.SoulMark) ~= nil

	Char.die(self, cause)

	if
		not Class.isA(self, J.Wraith)
		and soulMarked
		and Random.Float() < f32(f32(f32(0.4) * hero:pointsInTalent(J.Talent.NECROMANCERS_MINIONS)) / f32(3))
	then
		local Wraith = J.Wraith
		local w = Wraith.spawnAt(self.pos, Wraith)
		if w ~= nil then
			J.Buff.affect(w, J.Corruption)
			if Dungeon.level.heroFOV[self.pos] then
				J.CellEmitter.get(self.pos):burst(J.ShadowParticle.CURSE, 6)
				J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
			end
		end
	end
end

function Mob:lootChance(): number
	local hero = J.Dungeon.hero
	local lootChance = self._lootChance

	local dropBonus = J.RingOfWealth.dropChanceMultiplier(hero)

	local bhTracker = hero:buff(J.Talent.BountyHunterTracker)
	if bhTracker ~= nil then
		local prep = hero:buff(J.Preparation)
		if prep ~= nil then
			-- 2/4/8/16% per prep level, multiplied by talent points
			local bhBonus = f32(f32(0.02) * f32(2 ^ (prep:attackLevel() - 1)))
			bhBonus = f32(bhBonus * hero:pointsInTalent(J.Talent.BOUNTY_HUNTER))
			dropBonus = f32(dropBonus + bhBonus)
		end
	end

	dropBonus = f32(dropBonus + f32(J.ShardOfOblivion.lootChanceMultiplier() - 1))

	return f32(lootChance * dropBonus)
end

function Mob:rollToDropLoot()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local hero = Dungeon.hero
	if hero.lvl > self.maxLvl + 2 then
		return
	end

	local stolen = self:buff(J.MasterThievesArmband.StolenTracker)
	if stolen == nil or not stolen:itemWasStolen() then
		if Random.Float() < self:lootChance() then
			local loot = self:createLoot()
			if loot ~= nil then
				Dungeon.level:drop(loot, self.pos).sprite:drop()
			end
		end
	end

	--ring of wealth logic
	if J.Ring.getBuffedBonus(hero, J.RingOfWealth.Wealth) > 0 then
		local rolls = 1
		if self._properties:contains(Property.BOSS) then
			rolls = 15
		elseif self._properties:contains(Property.MINIBOSS) then
			rolls = 5
		end
		local RingOfWealth = J.RingOfWealth
		local bonus = RingOfWealth.tryForBonusDrop(hero, rolls)
		if bonus ~= nil and not bonus:isEmpty() then
			for _, b in bonus do
				Dungeon.level:drop(b, self.pos).sprite:drop()
			end
			RingOfWealth.showFlareForBonusDrop(self.sprite)
		end
	end

	--lucky enchant logic
	local LuckProc = J.Lucky.LuckProc
	if self:buff(LuckProc) ~= nil then
		Dungeon.level:drop(self:buff(LuckProc):genLoot(), self.pos).sprite:drop()
		J.Lucky.showFlare(self.sprite)
	end

	--soul eater talent
	if self:buff(J.SoulMark) ~= nil and Random.Int(10) < hero:pointsInTalent(J.Talent.SOUL_EATER) then
		J.Talent.onFoodEaten(hero, 0, nil)
	end
end

function Mob:createLoot(): any
	local Generator = J.Generator
	local Random = J.Random
	local loot = self.loot
	local item
	if Class.isA(loot, Generator.Category) then
		item = Generator.randomUsingDefaults(loot)
	elseif type(loot) == "table" and rawget(loot, "__fullName") ~= nil then
		local potions = J.ExoticPotion.regToExo
		local scrolls = J.ExoticScroll.regToExo
		if potions:containsKey(loot) then
			if Random.Float() < J.ExoticCrystals.consumableExoticChance() then
				return Generator.random(potions:get(loot))
			end
		elseif scrolls:containsKey(loot) then
			if Random.Float() < J.ExoticCrystals.consumableExoticChance() then
				return Generator.random(scrolls:get(loot))
			end
		end

		item = Generator.random(loot)
	else
		item = loot
	end
	return item
end

--how many mobs this one should count as when determining spawning totals
function Mob:spawningWeight(): number
	return 1
end

function Mob:reset(): boolean
	return false
end

function Mob:beckon(cell: number)
	self:notice()

	if self.state ~= self.HUNTING and self.state ~= self.FLEEING then
		self.state = self.WANDERING
	end
	self.target = cell
end

function Mob:description(): string
	return J.Messages.get(self, "desc")
end

function Mob:info(): string
	local Messages = J.Messages
	local desc = self:description()

	for _, b in self:buffs(J.ChampionEnemy) do
		desc ..= "\n\n_" .. Messages.titleCase(b:name()) .. "_\n" .. b:desc()
	end

	return desc
end

function Mob:notice()
	self.sprite:showAlert()
end

function Mob:yell(str: string)
	local GLog = J.GLog
	GLog.newLine()
	GLog.n('%s: "%s" ', J.Messages.titleCase(self:name()), str)
end

--some mobs have an associated landmark entry, which is added when the hero sees them
--mobs may also remove this landmark in some cases, such as when a quest is complete or they die
function Mob:landmark(): any
	return nil
end

-- ---------------- Sleeping ----------------

Sleeping.TAG = "SLEEPING"

function Sleeping:init(mob: any)
	self.mob = mob
end

function Sleeping:act(enemyInFOV: boolean, _justAlerted: boolean): boolean
	local mob = self.mob
	local TICK = J.Actor.TICK

	--debuffs cause mobs to wake as well
	for _, b in mob:buffs() do
		if b.type == J.Buff.buffType.NEGATIVE then
			self:awaken(enemyInFOV)
			if mob.state == mob.SLEEPING then
				mob:spend(TICK) --wait if we can't wake up for some reason
			end
			return true
		end
	end

	--can be awoken by the least stealthy hostile present, not necessarily just our target
	if enemyInFOV or (mob.enemy ~= nil and mob.enemy.invisible > 0) then
		local Dungeon = J.Dungeon
		local highestChance = math.huge
		local closestHostile = nil

		for _, ch in J.Actor.chars() do
			if
				mob.fieldOfView[ch.pos]
				and ch.invisible == 0
				and ch.alignment ~= mob.alignment
				and ch.alignment ~= Alignment.NEUTRAL
			then
				local bestChance = self:detectionChance(ch)
				--silent steps rogue talent, which also applies to rogue's shadow clone
				if
					(Class.isA(ch, J.Hero) or Class.isA(ch, J.ShadowClone.ShadowAlly))
					and Dungeon.hero:hasTalent(J.Talent.SILENT_STEPS)
				then
					if mob:distance(ch) >= 4 - Dungeon.hero:pointsInTalent(J.Talent.SILENT_STEPS) then
						bestChance = math.huge
					end
				end
				--flying characters are naturally stealthy
				if ch.flying and mob:distance(ch) >= 2 then
					bestChance = math.huge
				end
				if bestChance < highestChance then
					highestChance = bestChance
					closestHostile = ch
				end
			end
		end

		if closestHostile ~= nil and J.Random.Float() < self:detectionChance(closestHostile) then
			self:awaken(enemyInFOV)
			if mob.state == mob.SLEEPING then
				mob:spend(TICK) --wait if we can't wake up for some reason
			end
			return true
		end
	end

	mob.enemySeen = false
	mob:spend(TICK)

	return true
end

--chance is 1 in (distance + stealth)
function Sleeping:detectionChance(enemy: any): number
	local mob = self.mob
	return f32(1 / f32(mob:distance(enemy) + enemy:stealth()))
end

function Sleeping:awaken(enemyInFOV: boolean)
	local mob = self.mob
	if enemyInFOV then
		mob.enemySeen = true
		mob:notice()
		mob.state = mob.HUNTING
		mob.target = mob.enemy.pos
	else
		mob:notice()
		mob.state = mob.WANDERING
		mob.target = J.Dungeon.level:randomDestination(mob)
	end

	mob:spend(Mob.TIME_TO_WAKE_UP)
end

-- ---------------- Wandering ----------------

Wandering.TAG = "WANDERING"

function Wandering:init(mob: any)
	self.mob = mob
end

function Wandering:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if enemyInFOV and (justAlerted or J.Random.Float() < self:detectionChance(mob.enemy)) then
		return self:noticeEnemy()
	else
		return self:continueWandering()
	end
end

--chance is 1 in (distance/2 + stealth)
function Wandering:detectionChance(enemy: any): number
	local mob = self.mob
	return f32(1 / f32(f32(mob:distance(enemy) / 2) + enemy:stealth()))
end

function Wandering:noticeEnemy(): boolean
	local mob = self.mob
	mob.enemySeen = true

	mob:notice()
	mob.alerted = true
	mob.state = mob.HUNTING
	mob.target = mob.enemy.pos

	return true
end

function Wandering:continueWandering(): boolean
	local mob = self.mob
	mob.enemySeen = false

	local oldPos = mob.pos
	if mob.target ~= -1 and mob:getCloser(mob.target) then
		mob:spend(f32(1 / mob:speed()))
		return mob:moveSprite(oldPos, mob.pos)
	else
		mob.target = self:randomDestination()
		mob:spend(J.Actor.TICK)
	end

	return true
end

function Wandering:randomDestination(): number
	return J.Dungeon.level:randomDestination(self.mob)
end

-- ---------------- Hunting ----------------

Hunting.TAG = "HUNTING"

function Hunting:init(mob: any)
	self.mob = mob
	--prevents rare infinite loop cases
	self.recursing = false
end

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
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
			mob:spend(J.Actor.TICK)
			return true
		end

		local oldPos = mob.pos
		if mob.target ~= -1 and mob:getCloser(mob.target) then
			mob:spend(f32(1 / mob:speed()))
			return mob:moveSprite(oldPos, mob.pos)
		else
			return self:handleUnreachableTarget(enemyInFOV, justAlerted)
		end
	end
end

function Hunting:handleRecentAttackers(): boolean
	local mob = self.mob
	local Dungeon = J.Dungeon
	local swapped = false
	if not mob.recentlyAttackedBy:isEmpty() then
		for _, ch in mob.recentlyAttackedBy do
			if
				ch ~= nil
				and ch:isActive()
				and J.Actor.chars():contains(ch)
				and mob.alignment ~= ch.alignment
				and mob.fieldOfView[ch.pos]
				and ch.invisible == 0
				and not mob:isCharmedBy(ch)
			then
				if
					mob:canAttack(ch)
					or mob.enemy == nil
					or Dungeon.level:distance(mob.pos, ch.pos) < Dungeon.level:distance(mob.pos, mob.enemy.pos)
				then
					mob.enemy = ch
					mob.target = ch.pos
					swapped = true
				end
			end
		end
		mob.recentlyAttackedBy:clear()
	end
	return swapped
end

--Try to switch targets to another enemy that is closer or reachable
--unless we have already done that and still can't move toward them, then move on.
function Hunting:handleUnreachableTarget(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon = J.Dungeon

	--if we are large, and being attacked by an unreachable enemy out of FOV
	-- then try to 'side-step' a bit vs. a path to them, to try and put them into view
	if mob.enemy ~= nil and Char.hasProp(mob, Property.LARGE) and not enemyInFOV and justAlerted then
		local PathFinder = J.PathFinder
		PathFinder.buildDistanceMap(mob.enemy.pos, Dungeon.level.passable, 8)
		for _, i in PathFinder.NEIGHBOURS8 do
			if
				Dungeon.level.openSpace[mob.pos + i]
				and PathFinder.distance[mob.pos + i] <= PathFinder.distance[mob.pos]
			then
				mob.target = mob.pos + i
				return true
			end
		end
	end

	if not self.recursing then
		local oldEnemy = mob.enemy
		mob.enemy = nil
		mob.enemy = mob:chooseEnemy()
		if mob.enemy ~= nil and mob.enemy ~= oldEnemy then
			self.recursing = true
			local result = self:act(enemyInFOV, justAlerted)
			self.recursing = false
			return result
		end
	end

	mob:spend(J.Actor.TICK)
	if not enemyInFOV then
		mob.sprite:showLost()
		mob.state = mob.WANDERING
		mob.target = mob.WANDERING:randomDestination()
	end
	return true
end

-- ---------------- Investigating ----------------

--essentially a more aggressive version of wandering, where target pos is updated like hunting.
--not currently used directly by mobs outside of the vault, which also add more behaviour here
Investigating.TAG = "INVESTIGATING"

function Investigating:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if enemyInFOV then
		mob.target = mob.enemy.pos
	else
		--we lose our target BEFORE reaching their last known position
		if J.Dungeon.level:distance(mob.pos, mob.target) <= 1 then
			mob.sprite:showLost()
			mob.state = mob.WANDERING
			mob.target = mob.WANDERING:randomDestination()
			mob:spend(J.Actor.TICK)
			return true
		end
	end
	return Wandering.act(self, enemyInFOV, justAlerted)
end

--same detection chance as wandering

-- ---------------- Fleeing ----------------

Fleeing.TAG = "FLEEING"

function Fleeing:init(mob: any)
	self.mob = mob
end

function Fleeing:act(enemyInFOV: boolean, _justAlerted: boolean): boolean
	local mob = self.mob
	local TICK = J.Actor.TICK
	mob.enemySeen = enemyInFOV
	--triggers escape logic when 0-dist rolls a 6 or greater.
	if mob.enemy == nil or not enemyInFOV and 1 + J.Random.Int(J.Dungeon.level:distance(mob.pos, mob.target)) >= 6 then
		self:escaped()
		if mob.state ~= mob.FLEEING then
			mob:spend(TICK)
			return true
		end

	--if enemy isn't in FOV, keep running from their previous position.
	elseif enemyInFOV then
		mob.target = mob.enemy.pos
	end

	local oldPos = mob.pos
	if mob.target ~= -1 and mob:getFurther(mob.target) then
		mob:spend(f32(1 / mob:speed()))
		return mob:moveSprite(oldPos, mob.pos)
	else
		mob:spend(TICK)
		self:nowhereToRun()

		return true
	end
end

function Fleeing:escaped()
	--does nothing by default, some enemies have special logic for this
end

--enemies will turn and fight if they have nowhere to run and aren't affect by terror
function Fleeing:nowhereToRun()
	local mob = self.mob
	if mob:buff(J.Terror) == nil and mob:buff(J.Dread) == nil then
		if mob.enemySeen then
			mob.sprite:showStatus(J.CharSprite.WARNING, J.Messages.get(Mob, "rage"))
			mob.state = mob.HUNTING
		else
			mob.state = mob.WANDERING
		end
	end
end

-- ---------------- Passive ----------------

Passive.TAG = "PASSIVE"

function Passive:init(mob: any)
	self.mob = mob
end

function Passive:act(enemyInFOV: boolean, _justAlerted: boolean): boolean
	local mob = self.mob
	mob.enemySeen = enemyInFOV
	mob:spend(J.Actor.TICK)
	return true
end

-- *** Alternative investigating, wandering, and sleeping behaviour for stealth gameplay ***
-- Currently exclusively used in the dwarven vault

--swaps AI logic for stealth gameplay.
-- This is persisted over save/load, mobs with custom AI logic may need to override this
function Mob:activateSteathGameplayBehaviour()
	if not self.usingStealthGamePlay then
		self.usingStealthGamePlay = true
		local oldInvestigate = self.INVESTIGATING
		self.INVESTIGATING = Class.make(StealthGameplayInvestigating, self)
		if self.state == oldInvestigate then
			self.state = self.INVESTIGATING
		end

		local oldWander = self.WANDERING
		self.WANDERING = Class.make(StealthGameplayWandering, self)
		if self.state == oldWander then
			self.state = self.WANDERING
		end

		local oldSleep = self.SLEEPING
		self.SLEEPING = Class.make(StealthGameplaySleeping, self)
		if self.state == oldSleep then
			self.state = self.SLEEPING
		end
	end
end

function StealthGameplayInvestigating:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if enemyInFOV then
		mob.investigatingTurns += 1
	else
		mob.investigatingTurns = 0
	end
	return Investigating.act(self, enemyInFOV, justAlerted)
end

--chance is 1 in (distance/2 + stealth) at base (classic wandering), but reduced if enemy was only just seen
function StealthGameplayInvestigating:detectionChance(enemy: any): number
	local mob = self.mob
	local chance = f32(1 / f32(f32(mob:distance(enemy) / 2) + enemy:stealth()))
	if mob.investigatingTurns == 1 and chance <= 1 then
		chance = f32(chance - f32(0.33))
	end
	return chance
end

function Mob:setupStealthGameplayWanderPositions(wanderPositions: any, startingIdx: number)
	self.wanderPositions = wanderPositions
	self.wanderPosIdx = startingIdx
end

function StealthGameplayWandering:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	return Wandering.act(self, enemyInFOV, justAlerted)
end

function StealthGameplayWandering:detectionChance(enemy: any): number
	local mob = self.mob
	local level = J.Dungeon.level
	local PointF = J.PointF
	--defaults to 1 in (distance + stealth) (classic sleeping detection)
	if not level:adjacent(mob.pos, mob.previousPos) then
		return f32(1 / f32(mob:distance(enemy) + enemy:stealth()))
	end

	local movementDir = f32(PointF.angle(level:cellToPoint(mob.previousPos), level:cellToPoint(mob.pos)) / PointF.G2R)
	local enemyDir = f32(PointF.angle(level:cellToPoint(mob.pos), level:cellToPoint(enemy.pos)) / PointF.G2R)
	--classic wandering detection if enemy is touching a 75 degree cone of vision and within 6 tiles
	if math.abs(f32(enemyDir - movementDir)) <= f32(37.5) and level:distance(mob.pos, enemy.pos) <= 6 then
		return f32(1 / f32(f32(mob:distance(enemy) / 2) + enemy:stealth()))
	--classic sleeping (i.e. default) detection if enemy is touching a 150 degree vision cone
	elseif math.abs(f32(enemyDir - movementDir)) <= 75 then
		return f32(1 / f32(mob:distance(enemy) + enemy:stealth()))
	--otherwise uses very low chance detection (1/8 at 2 tiles, 0% at 3+)
	else
		local chance = f32(1 / f32(f32(mob:distance(enemy) + enemy:stealth()) ^ 3))
		if chance < f32(0.1) then
			return 0
		else
			return chance
		end
	end
end

function StealthGameplayWandering:noticeEnemy(): boolean
	local mob = self.mob
	local Dungeon = J.Dungeon
	Wandering.noticeEnemy(self)
	mob.alerted = false
	mob.state = mob.INVESTIGATING
	mob.investigatingTurns = 0
	mob.sprite:showInvestigate()
	mob:spend(J.Actor.TICK)
	--hero must know if they are detected
	if not Dungeon.level.heroFOV[mob.pos] then
		J.Buff.affect(Dungeon.hero, J.TalismanOfForesight.CharAwareness, 1).charID = mob:id()
	end
	return true
end

function StealthGameplayWandering:randomDestination(): number
	local mob = self.mob
	--stay still by default if given no other wandering behaviour
	if mob.wanderPositions == nil then
		mob.wanderPositions = J.JArray.new(1, 0)
		mob.wanderPositions[0] = mob.pos
	end

	local wanderPos = mob.wanderPositions[mob.wanderPosIdx]
	if wanderPos == mob.pos then
		if mob.wanderPositions.length > 1 then
			mob.wanderPosIdx += 1
			if mob.wanderPosIdx == mob.wanderPositions.length then
				mob.wanderPosIdx = 0
			end
			wanderPos = mob.wanderPositions[mob.wanderPosIdx]
		else
			--reset this, representing the mob looking around in place
			mob.previousPos = mob.pos
			mob.sprite:idle()
		end
	end
	return wanderPos
end

function StealthGameplaySleeping:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	--stay still by default if given no other wandering behaviour
	if mob.wanderPositions == nil then
		mob.wanderPositions = J.JArray.new(1, 0)
		mob.wanderPositions[0] = mob.pos
	end
	return Sleeping.act(self, enemyInFOV, justAlerted)
end

function StealthGameplaySleeping:awaken(enemyInFOV: boolean)
	local mob = self.mob
	local Dungeon = J.Dungeon
	Sleeping.awaken(self, enemyInFOV)
	if mob.state == mob.HUNTING then
		mob.alerted = false
		mob.state = mob.INVESTIGATING
		mob.investigatingTurns = 0
		mob.sprite:showInvestigate()
		--hero must know if they are detected
		if not Dungeon.level.heroFOV[mob.pos] then
			J.Buff.affect(Dungeon.hero, J.TalismanOfForesight.CharAwareness, 1).charID = mob:id()
		end
	end
end

--chance is 1 in (distance + stealth)^2
--set to 0 if below 10% (usually happens at 4+ distance)
function StealthGameplaySleeping:detectionChance(enemy: any): number
	local mob = self.mob
	local chance = f32(1 / f32(f32(mob:distance(enemy) + enemy:stealth()) ^ 2))
	if chance < f32(0.1) then
		return 0
	else
		return chance
	end
end

-- ---------------- allies held between floors ----------------

-- holdAllies(level) and holdAllies(level, holdFromPos): the hero's position by default
function Mob.holdAllies(level: any, holdFromPos: number?)
	local Dungeon = J.Dungeon
	if holdFromPos == nil then
		holdFromPos = Dungeon.hero.pos
	end
	heldAllies:clear()
	for _, mob in level.mobs:toArray() do
		--preserve directable allies or empowered intelligent allies no matter where they are
		if Class.isA(mob, J.DirectableAlly) or (mob.intelligentAlly and J.PowerOfMany.getPoweredAlly() == mob) then
			if Class.isA(mob, J.DirectableAlly) then
				mob:clearDefensingPos()
			end
			level.mobs:remove(mob)
			heldAllies:add(mob)

		--preserve other intelligent allies if they are near the hero
		elseif
			mob.alignment == Alignment.ALLY
			and mob.intelligentAlly
			and Dungeon.level:distance(holdFromPos, mob.pos) <= 5
		then
			level.mobs:remove(mob)
			heldAllies:add(mob)
		end
	end
end

-- restoreAllies(level, pos) and restoreAllies(level, pos, gravitatePos): -1 by default
function Mob.restoreAllies(level: any, pos: number, gravitatePos: number?)
	local Dungeon = J.Dungeon
	local gravitate = gravitatePos or -1
	if not heldAllies:isEmpty() then
		local candidatePositions = Class.make(J.ArrayList)
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if
				not Dungeon.level.solid[i + pos]
				and not Dungeon.level.avoid[i + pos]
				and level:findMob(i + pos) == nil
			then
				candidatePositions:add(i + pos)
			end
		end

		--gravitate pos sets a preferred location for allies to be closer to
		if gravitate == -1 then
			-- java.util.Collections.shuffle(list): Collections' own generator (PORTING.md section 4)
			J.Collections.shuffle(candidatePositions)
		else
			J.Collections.sort(candidatePositions, function(t1: number, t2: number): number
				return Dungeon.level:distance(gravitate, t1) - Dungeon.level:distance(gravitate, t2)
			end)
		end

		local PowerBuff = J.PowerOfMany.PowerBuff

		--can only have one empowered ally at once, prioritize incoming ally
		if J.Stasis.getStasisAlly() ~= nil then
			for _, mob in level.mobs:toArray() do
				if mob:buff(PowerBuff) ~= nil then
					mob:buff(PowerBuff):detach()
				end
			end
		end

		for _, ally in heldAllies do
			--can only have one empowered ally at once, prioritize incoming ally
			if ally:buff(PowerBuff) ~= nil then
				for _, mob in level.mobs:toArray() do
					if mob:buff(PowerBuff) ~= nil then
						mob:buff(PowerBuff):detach()
					end
				end
			end

			level.mobs:add(ally)
			ally.state = ally.WANDERING

			if not candidatePositions:isEmpty() then
				ally.pos = candidatePositions:removeAt(0)
			else
				ally.pos = pos
			end
			if ally.sprite ~= nil then
				ally.sprite:place(ally.pos)
			end

			if ally.fieldOfView == nil or ally.fieldOfView.length ~= level:length() then
				ally.fieldOfView = J.JArray.new(level:length(), false)
			end
			Dungeon.level:updateFieldOfView(ally, ally.fieldOfView)
		end
	end
	heldAllies:clear()
end

function Mob.clearHeldAllies()
	heldAllies:clear()
end

return Mob
