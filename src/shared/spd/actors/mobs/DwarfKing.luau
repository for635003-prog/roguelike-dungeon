-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DwarfKing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested DKGhoul, DKMonk, DKWarlock, DKGolem, Summoning, KingDamager and
-- DKBarrior (DwarfKing.DKGhoul and so on). The private overloads summonSubject(delay) and
-- summonSubject(delay, type) are one method: with no type it picks one, as the first does
-- (docs/PORTING.md section 3). getSubjects' HashSet of mobs iterates in insertion order, where
-- Java's follows identity hashes (section 4). Checked against the compiled original by
-- tests/spec/city_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local DwarfKing = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DwarfKing", Mob)

local NONE = 0
local LINK = 1
local TELE = 2

local PHASE = "phase"
local SUMMONS_MADE = "summons_made"

local SUMMON_CD = "summon_cd"
local ABILITY_CD = "ability_cd"
local LAST_ABILITY = "last_ability"

local function strongerBosses(): boolean
	return J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES)
end

function DwarfKing:init()
	Mob.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.KingSprite

	self.HT = if strongerBosses() then 450 else 300
	self.HP = self.HT
	self.EXP = 40
	self._defenseSkill = 22

	self._properties:add(Property.BOSS)
	self._properties:add(Property.UNDEAD)

	self.phase = 1
	self.summonsMade = 0

	self.summonCooldown = 0
	self.abilityCooldown = 0
	self.MIN_COOLDOWN = if strongerBosses() then 8 else 10
	self.MAX_COOLDOWN = if strongerBosses() then 10 else 14

	self.lastAbility = 0
end

function DwarfKing:damageRoll(): number
	return J.Random.NormalIntRange(15, 25)
end

function DwarfKing:attackSkill(_target: any): number
	return 26
end

function DwarfKing:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 10)
end

function DwarfKing:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(PHASE, self.phase)
	bundle:put(SUMMONS_MADE, self.summonsMade)
	bundle:put(SUMMON_CD, self.summonCooldown)
	bundle:put(ABILITY_CD, self.abilityCooldown)
	bundle:put(LAST_ABILITY, self.lastAbility)
end

function DwarfKing:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.phase = bundle:getInt(PHASE)
	self.summonsMade = bundle:getInt(SUMMONS_MADE)
	self.summonCooldown = bundle:getFloat(SUMMON_CD)
	self.abilityCooldown = bundle:getFloat(ABILITY_CD)
	self.lastAbility = bundle:getInt(LAST_ABILITY)

	if self.phase == 2 then
		self._properties:add(J.Char.Property.IMMOVABLE)
	end

	local BossHealthBar = J.BossHealthBar
	BossHealthBar.assignBoss(self)
	if self.phase == 3 then
		BossHealthBar.bleed(true)
	end
end

-- the scream every wave of phase 2 starts with
local function scream(self: any)
	local Speck = J.Speck
	self.sprite:centerEmitter():start(Speck.factory(Speck.SCREAM), f32(0.4), 2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)
end

function DwarfKing:act(): boolean
	local Random, Messages = J.Random, J.Messages
	local TICK = J.Actor.TICK
	local DKGhoul, DKMonk, DKWarlock, DKGolem =
		DwarfKing.DKGhoul, DwarfKing.DKMonk, DwarfKing.DKWarlock, DwarfKing.DKGolem
	if self.pos == J.CityBossLevel.throne then
		self:throwItems()
	end

	if self.phase == 1 then
		if self.summonCooldown <= 0 and self:summonSubject(if strongerBosses() then 2 else 3) then
			self.summonsMade += 1
			self.summonCooldown = f32(self.summonCooldown + Random.NormalIntRange(self.MIN_COOLDOWN, self.MAX_COOLDOWN))
		elseif self.summonCooldown > 0 then
			self.summonCooldown = f32(self.summonCooldown - 1)
		end

		if self.paralysed > 0 then
			self:spend(TICK)
			return true
		end

		if self.abilityCooldown <= 0 then
			if self.lastAbility == NONE then
				--50/50 either ability
				self.lastAbility = if Random.Int(2) == 0 then LINK else TELE
			elseif self.lastAbility == LINK then
				--more likely to use tele
				self.lastAbility = if Random.Int(8) == 0 then LINK else TELE
			else
				--more likely to use link
				self.lastAbility = if Random.Int(8) ~= 0 then LINK else TELE
			end

			if self.lastAbility == LINK and self:lifeLinkSubject() then
				self.abilityCooldown =
					f32(self.abilityCooldown + Random.NormalIntRange(self.MIN_COOLDOWN, self.MAX_COOLDOWN))
				self:spend(TICK)
				return true
			elseif self:teleportSubject() then
				self.lastAbility = TELE
				self.abilityCooldown =
					f32(self.abilityCooldown + Random.NormalIntRange(self.MIN_COOLDOWN, self.MAX_COOLDOWN))
				self:spend(TICK)
				return true
			end
		else
			self.abilityCooldown = f32(self.abilityCooldown - 1)
		end
	elseif self.phase == 2 then
		if strongerBosses() then
			--challenge logic
			if self.summonsMade < 6 then
				if self.summonsMade == 0 then
					scream(self)
					self:yell(Messages.get(self, "wave_1"))
				end
				self:summonSubject(3, DKGhoul)
				self:summonSubject(3, DKGhoul)
				self:spend(3 * TICK)
				self.summonsMade += 2
				return true
			elseif self:shielding() <= 300 and self.summonsMade < 12 then
				if self.summonsMade == 6 then
					scream(self)
					self:yell(Messages.get(self, "wave_2"))
				end
				self:summonSubject(3, DKGhoul)
				self:summonSubject(3, DKGhoul)
				if self.summonsMade == 6 then
					self:summonSubject(3, DKMonk)
				else
					self:summonSubject(3, DKWarlock)
				end
				self.summonsMade += 3
				self:spend(3 * TICK)
				return true
			elseif self:shielding() <= 150 and self.summonsMade < 18 then
				if self.summonsMade == 12 then
					scream(self)
					self:yell(Messages.get(self, "wave_3"))
					self:summonSubject(3, DKWarlock)
					self:summonSubject(3, DKMonk)
					self:summonSubject(3, DKGhoul)
					self:summonSubject(3, DKGhoul)
					self.summonsMade += 4
					self:spend(3 * TICK)
				else
					self:summonSubject(3, DKGolem)
					self:summonSubject(3, DKGolem)
					self.summonsMade += 2
					self:spend(TICK)
				end
				return true
			else
				self:spend(TICK)
				return true
			end
		else
			--non-challenge logic
			if self.summonsMade < 4 then
				if self.summonsMade == 0 then
					scream(self)
					self:yell(Messages.get(self, "wave_1"))
				end
				self:summonSubject(3, DKGhoul)
				self:spend(3 * TICK)
				self.summonsMade += 1
				return true
			elseif self:shielding() <= 200 and self.summonsMade < 8 then
				if self.summonsMade == 4 then
					scream(self)
					self:yell(Messages.get(self, "wave_2"))
				end
				if self.summonsMade == 7 then
					self:summonSubject(3, if Random.Int(2) == 0 then DKMonk else DKWarlock)
				else
					self:summonSubject(3, DKGhoul)
				end
				self.summonsMade += 1
				self:spend(TICK)
				return true
			elseif self:shielding() <= 100 and self.summonsMade < 12 then
				scream(self)
				self:yell(Messages.get(self, "wave_3"))
				self:summonSubject(4, DKWarlock)
				self:summonSubject(4, DKMonk)
				self:summonSubject(4, DKGhoul)
				self:summonSubject(4, DKGhoul)
				self.summonsMade = 12
				self:spend(TICK)
				return true
			else
				self:spend(TICK)
				return true
			end
		end
	elseif self.phase == 3 and self:buffs(DwarfKing.Summoning):size() < 4 then
		if self:summonSubject(if strongerBosses() then 2 else 3) then
			self.summonsMade += 1
		end
	end

	return Mob.act(self)
end

-- private boolean summonSubject(int delay) and summonSubject(int delay, Class<? extends Mob> type)
function DwarfKing:summonSubject(delay: number, type: any?): boolean
	if type == nil then
		local Random = J.Random
		local DKMonk, DKWarlock = DwarfKing.DKMonk, DwarfKing.DKWarlock
		if strongerBosses() then
			--every 3rd summon is always a monk or warlock, otherwise ghoul
			--except every 9th summon, which is a golem!
			if self.summonsMade % 3 == 2 then
				if self.summonsMade % 9 == 8 then
					return self:summonSubject(delay, DwarfKing.DKGolem)
				else
					return self:summonSubject(delay, if Random.Int(2) == 0 then DKMonk else DKWarlock)
				end
			else
				return self:summonSubject(delay, DwarfKing.DKGhoul)
			end
		else
			--every 4th summon is always a monk or warlock, otherwise ghoul
			if self.summonsMade % 4 == 3 then
				return self:summonSubject(delay, if Random.Int(2) == 0 then DKMonk else DKWarlock)
			else
				return self:summonSubject(delay, DwarfKing.DKGhoul)
			end
		end
	end

	local s = Class.make(DwarfKing.Summoning)
	s.pos = J.Dungeon.level:getSummoningPos()
	if s.pos == -1 then
		return false
	end
	s.summon = type
	s.delay = delay
	s:attachTo(self)
	return true
end

-- private HashSet<Mob> getSubjects()
function DwarfKing:getSubjects(): any
	local subjects = Class.make(J.HashSet)
	for _, m in J.Dungeon.level.mobs do
		if
			m.alignment == self.alignment
			and (Class.isA(m, J.Ghoul) or Class.isA(m, J.Monk) or Class.isA(m, J.Warlock) or Class.isA(m, J.Golem))
		then
			subjects:add(m)
		end
	end
	return subjects
end

-- private boolean lifeLinkSubject()
function DwarfKing:lifeLinkSubject(): boolean
	local Dungeon, Buff, LifeLink = J.Dungeon, J.Buff, J.LifeLink
	local furthest = nil

	for _, m in self:getSubjects() do
		local alreadyLinked = false
		for _, l in m:buffs(LifeLink) do
			if l.object == self:id() then
				alreadyLinked = true
			end
		end
		if not alreadyLinked then
			if
				furthest == nil
				or Dungeon.level:distance(self.pos, furthest.pos) < Dungeon.level:distance(self.pos, m.pos)
			then
				furthest = m
			end
		end
	end

	if furthest ~= nil then
		Buff.append(furthest, LifeLink, 100).object = self:id()
		Buff.append(self, LifeLink, 100).object = furthest:id()
		self:yell(J.Messages.get(self, "lifelink_" .. J.Random.IntRange(1, 2)))
		self.sprite.parent:add(
			Class.make(J.Beam.HealthRay, self.sprite:destinationCenter(), furthest.sprite:destinationCenter())
		)
		J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
		return true
	end
	return false
end

-- private boolean teleportSubject()
function DwarfKing:teleportSubject(): boolean
	local Dungeon, Actor, PathFinder, Ballistica = J.Dungeon, J.Actor, J.PathFinder, J.Ballistica
	local enemy = self.enemy
	if enemy == nil then
		return false
	end

	local furthest = nil
	local level = Dungeon.level

	for _, m in self:getSubjects() do
		if furthest == nil or level:distance(self.pos, furthest.pos) < level:distance(self.pos, m.pos) then
			furthest = m
		end
	end

	if furthest ~= nil then
		local bestDist
		local bestPos = self.pos

		local trajectory = Class.make(Ballistica, enemy.pos, self.pos, Ballistica.STOP_TARGET)
		local targetCell = trajectory.path:get(trajectory.dist + 1)
		--if the position opposite the direction of the hero is open, go there
		if Actor.findChar(targetCell) == nil and not level.solid[targetCell] then
			bestPos = targetCell

		--Otherwise go to the neighbour cell that's open and is furthest
		else
			bestDist = level:trueDistance(self.pos, enemy.pos)

			for _, i in PathFinder.NEIGHBOURS8 do
				if
					Actor.findChar(self.pos + i) == nil
					and not level.solid[self.pos + i]
					and level:trueDistance(self.pos + i, enemy.pos) > bestDist
				then
					bestPos = self.pos + i
					bestDist = level:trueDistance(self.pos + i, enemy.pos)
				end
			end
		end

		Actor.add(Class.make(J.Pushing, self, self.pos, bestPos))
		self.pos = bestPos

		--find closest cell that's adjacent to enemy, place subject there
		bestDist = level:trueDistance(enemy.pos, self.pos)
		bestPos = enemy.pos
		for _, i in PathFinder.NEIGHBOURS8 do
			if
				Actor.findChar(enemy.pos + i) == nil
				and not level.solid[enemy.pos + i]
				and level:trueDistance(enemy.pos + i, self.pos) < bestDist
			then
				bestPos = enemy.pos + i
				bestDist = level:trueDistance(enemy.pos + i, self.pos)
			end
		end

		if bestPos ~= enemy.pos then
			J.ScrollOfTeleportation.appear(furthest, bestPos)
		end
		self:yell(J.Messages.get(self, "teleport_" .. J.Random.IntRange(1, 2)))
		return true
	end
	return false
end

function DwarfKing:notice()
	Mob.notice(self)
	local BossHealthBar = J.BossHealthBar
	if not BossHealthBar.isAssigned() then
		BossHealthBar.assignBoss(self)
		self:yell(J.Messages.get(self, "notice"))
		local GhostHero = J.DriedRose.GhostHero
		for _, ch in J.Actor.chars() do
			if Class.isA(ch, GhostHero) then
				ch:sayBoss()
			end
		end
	end
end

function DwarfKing:isInvulnerable(effect: any): boolean
	if effect == DwarfKing.KingDamager then
		return false
	else
		return self.phase == 2 or Mob.isInvulnerable(self, effect)
	end
end

function DwarfKing:damage(dmg: number, src: any)
	local Dungeon, Statistics, Messages = J.Dungeon, J.Statistics, J.Messages
	local Buff, CharSprite, Property = J.Buff, J.CharSprite, J.Char.Property
	local RingOfForce = J.RingOfForce
	--hero counts as unarmed if they aren't attacking with a weapon and aren't benefiting from force
	-- selene: allow(if_same_then_else)
	if
		src == Dungeon.hero
		and (not RingOfForce.fightingUnarmed(Dungeon.hero) or Dungeon.hero:buff(RingOfForce.Force) ~= nil)
	then
		Statistics.qualifiedForBossChallengeBadge = false
	--Corrosion, corruption, and regrowth do no direct damage and so have their own custom logic
	--Transfusion damages DK and so doesn't need custom logic
	--Lightning has custom logic so that chaining it doesn't DQ for the badge
	elseif Class.isA(src, J.Wand) and not Class.isA(src, J.WandOfLightning) then
		Statistics.qualifiedForBossChallengeBadge = false
	--Only damage-dealing spells from the Cleric
	elseif Class.isA(src, J.ClericSpell) then
		Statistics.qualifiedForBossChallengeBadge = false
	end

	local DeferedDamage = J.Viscosity.DeferedDamage
	if self:isInvulnerable(Class.of(src)) then
		Mob.damage(self, dmg, src)
		return
	elseif self.phase == 3 and not Class.isA(src, DeferedDamage) then
		if dmg >= 0 then
			local deferred = Buff.affect(self, DeferedDamage)
			deferred:extend(dmg)

			self.sprite:showStatus(CharSprite.WARNING, Messages.get(J.Viscosity, "deferred", dmg))
		end
		return
	end
	local preHP = self.HP
	Mob.damage(self, dmg, src)

	local lock = Dungeon.hero:buff(J.LockedFloor)
	if lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
		if strongerBosses() then
			lock:addTime(f32(dmg / f32(5)))
		else
			lock:addTime(f32(dmg / f32(3)))
		end
	end

	if self.phase == 1 then
		local dmgTaken = preHP - self.HP
		self.abilityCooldown = f32(self.abilityCooldown - f32(dmgTaken / f32(8)))
		self.summonCooldown = f32(self.summonCooldown - f32(dmgTaken / f32(8)))
		if self.HP <= (if strongerBosses() then 100 else 50) then
			self.HP = (if strongerBosses() then 100 else 50)
			self.sprite:showStatus(CharSprite.POSITIVE, Messages.get(self, "invulnerable"))
			J.ScrollOfTeleportation.appear(self, J.CityBossLevel.throne)
			self._properties:add(Property.IMMOVABLE)
			self.phase = 2
			self.summonsMade = 0
			self.sprite:idle()
			Buff.affect(self, DwarfKing.DKBarrior):setShield(self.HT)
			for _, s in self:buffs(DwarfKing.Summoning) do
				s:detach()
			end
			local Bestiary = J.Bestiary
			Bestiary.skipCountingEncounters = true
			for _, m in self:getSubjects() do
				m:die(nil)
			end
			Bestiary.skipCountingEncounters = false
			for _, b in self:buffs() do
				if Class.isA(b, J.LifeLink) then
					b:detach()
				end
			end
		end
	elseif self.phase == 2 and self:shielding() == 0 then
		self._properties:remove(Property.IMMOVABLE)
		self.phase = 3
		self.summonsMade = 1 --monk/warlock on 3rd summon
		local Speck = J.Speck
		self.sprite:centerEmitter():start(Speck.factory(Speck.SCREAM), f32(0.4), 2)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)
		self:yell(Messages.get(self, "enraged", Dungeon.hero:name()))
		J.BossHealthBar.bleed(true)
		J.Game.runOnRenderThread(function()
			local Music = J.Music
			Music.INSTANCE:fadeOut(f32(0.5), function()
				Music.INSTANCE:play(J.Assets.Music.CITY_BOSS_FINALE, true)
			end)
		end)
	elseif self.phase == 3 and preHP > 20 and self.HP < 20 and self:isAlive() then
		self:yell(Messages.get(self, "losing"))
	end
end

function DwarfKing:isAlive(): boolean
	return Mob.isAlive(self) or self.phase ~= 3
end

function DwarfKing:die(cause: any)
	local Dungeon, Statistics, Badges = J.Dungeon, J.Statistics, J.Badges
	local CityBossLevel = J.CityBossLevel

	J.GameScene.bossSlain()

	Mob.die(self, cause)

	local level = Dungeon.level
	local h = level.heaps:get(CityBossLevel.throne)
	if h ~= nil then
		for _, i in h.items do
			level:drop(i, CityBossLevel.throne + level:width())
		end
		h:destroy()
	end

	if self.pos == CityBossLevel.throne then
		level:drop(Class.make(J.KingsCrown), self.pos + level:width()).sprite:drop(self.pos)
	else
		level:drop(Class.make(J.KingsCrown), self.pos).sprite:drop()
	end

	Badges.validateBossSlain()
	if Statistics.qualifiedForBossChallengeBadge then
		Badges.validateBossChallengeCompleted()
	end
	Statistics.bossScores[3] += 4000

	level:unseal()

	local Bestiary = J.Bestiary
	Bestiary.skipCountingEncounters = true
	for _, m in self:getSubjects() do
		m:die(nil)
	end
	Bestiary.skipCountingEncounters = false

	local beacon = Dungeon.hero.belongings:getItem(J.LloydsBeacon)
	if beacon ~= nil then
		beacon:upgrade()
	end

	--cleanses degrade that may have been applied by a DK warlock, mainly for convenience
	if Dungeon.hero:buff(J.Degrade) ~= nil then
		Dungeon.hero:buff(J.Degrade):detach()
	end

	self:yell(J.Messages.get(self, "defeated"))
end

function DwarfKing:isImmune(effect: any): boolean
	--immune to damage amplification from doomed in 2nd phase or later, but it can still be applied
	if self.phase > 1 and effect == J.Doom and self:buff(J.Doom) ~= nil then
		return true
	end
	return Mob.isImmune(self, effect)
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DwarfKing$"

-- ---------- DwarfKing.DKGhoul, DKMonk, DKWarlock, DKGolem (public static) ----------

local Ghoul = J.Ghoul
local DKGhoul = Class.new(PREFIX .. "DKGhoul", Ghoul)
DwarfKing.DKGhoul = DKGhoul

function DKGhoul:init()
	Ghoul.init(self)
	self._properties:add(J.Char.Property.BOSS_MINION)
	self.state = self.HUNTING
end

function DKGhoul:act(): boolean
	self.partnerID = -2 --no partners
	return Ghoul.act(self)
end

local Monk = J.Monk
local DKMonk = Class.new(PREFIX .. "DKMonk", Monk)
DwarfKing.DKMonk = DKMonk

function DKMonk:init()
	Monk.init(self)
	self._properties:add(J.Char.Property.BOSS_MINION)
	self.state = self.HUNTING
end

local Warlock = J.Warlock
local DKWarlock = Class.new(PREFIX .. "DKWarlock", Warlock)
DwarfKing.DKWarlock = DKWarlock

function DKWarlock:init()
	Warlock.init(self)
	self._properties:add(J.Char.Property.BOSS_MINION)
	self.state = self.HUNTING
end

function DKWarlock:zap()
	if self.enemy == J.Dungeon.hero then
		J.Statistics.bossScores[3] -= 400
	end
	Warlock.zap(self)
end

local Golem = J.Golem
local DKGolem = Class.new(PREFIX .. "DKGolem", Golem)
DwarfKing.DKGolem = DKGolem

function DKGolem:init()
	Golem.init(self)
	self._properties:add(J.Char.Property.BOSS_MINION)
	self.state = self.HUNTING
end

-- ---------- DwarfKing.Summoning (public static, a Buff) ----------

local Buff = J.Buff
local Summoning = Class.new(PREFIX .. "Summoning", Buff)
DwarfKing.Summoning = Summoning

function Summoning:init()
	Buff.init(self)
	self.delay = 0
	self.pos = 0
	self.summon = nil

	self.particles = nil
end

function Summoning:getPos(): number
	return self.pos
end

function Summoning:act(): boolean
	local Dungeon, Actor, Random, Sample, Sounds = J.Dungeon, J.Actor, J.Random, J.Sample, J.Assets.Sounds
	self.delay -= 1

	if self.delay <= 0 then
		local summon = self.summon
		if summon == DKGolem then
			self.particles:burst(J.SparkParticle.FACTORY, 10)
			Sample.INSTANCE:play(Sounds.CHARGEUP)
		elseif summon == DKWarlock then
			self.particles:burst(J.ShadowParticle.CURSE, 10)
			Sample.INSTANCE:play(Sounds.CURSED)
		elseif summon == DKMonk then
			self.particles:burst(J.ElmoParticle.FACTORY, 10)
			Sample.INSTANCE:play(Sounds.BURNING)
		else
			local Speck = J.Speck
			self.particles:burst(Speck.factory(Speck.BONE), 10)
			Sample.INSTANCE:play(Sounds.BONES)
		end
		self.particles = nil

		local level = Dungeon.level
		if Actor.findChar(self.pos) ~= nil then
			local candidates = Class.make(J.ArrayList)
			for _, i in J.PathFinder.NEIGHBOURS8 do
				if level.passable[self.pos + i] and Actor.findChar(self.pos + i) == nil then
					candidates:add(self.pos + i)
				end
			end
			if not candidates:isEmpty() then
				self.pos = Random.element(candidates)
			end
		end

		--kill sheep that are right on top of the spawner instead of failing to spawn
		if Class.isA(Actor.findChar(self.pos), J.Sheep) then
			Actor.findChar(self.pos):die(nil)
		end

		if Actor.findChar(self.pos) == nil then
			local m = J.Reflection.newInstance(summon)
			m.pos = self.pos
			m.maxLvl = -2
			J.GameScene.add(m)
			level:occupyCell(m)
			m.state = m.HUNTING
			if self.target.phase == 2 then
				Buff.affect(m, DwarfKing.KingDamager)
			end
		else
			local ch = Actor.findChar(self.pos)
			ch:damage(Random.NormalIntRange(20, 40), self)
			if self.target.phase == 2 then
				if strongerBosses() then
					self.target:damage(self.target.HT // 18, Class.make(DwarfKing.KingDamager))
				else
					self.target:damage(self.target.HT // 12, Class.make(DwarfKing.KingDamager))
				end
			end
			if not ch:isAlive() and ch == Dungeon.hero then
				local Messages = J.Messages
				Dungeon.fail(DwarfKing)
				J.GLog.n(Messages.capitalize(Messages.get(J.Char, "kill", Messages.get(DwarfKing, "name"))))
			end
		end

		self:detach()
	end

	self:spend(Actor.TICK)
	return true
end

function Summoning:fx(on: boolean)
	if on and (self.particles == nil or self.particles.parent == nil) then
		self.particles = J.CellEmitter.get(self.pos)
		local particles = self.particles
		local summon = self.summon

		if summon == DKGolem then
			particles:pour(J.SparkParticle.STATIC, f32(0.05))
		elseif summon == DKWarlock then
			particles:pour(J.ShadowParticle.UP, f32(0.1))
		elseif summon == DKMonk then
			particles:pour(J.ElmoParticle.FACTORY, f32(0.1))
		else
			local Speck = J.Speck
			particles:pour(Speck.factory(Speck.RATTLE), f32(0.1))
		end
	elseif not on and self.particles ~= nil then
		self.particles.on = false
	end
end

local DELAY = "delay"
local POS = "pos"
local SUMMON = "summon"

function Summoning:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(DELAY, self.delay)
	bundle:put(POS, self.pos)
	bundle:put(SUMMON, self.summon)
end

function Summoning:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.delay = bundle:getInt(DELAY)
	self.pos = bundle:getInt(POS)
	self.summon = bundle:getClass(SUMMON)
end

-- ---------- DwarfKing.KingDamager (public static, a Buff) ----------

local KingDamager = Class.new(PREFIX .. "KingDamager", Buff)
DwarfKing.KingDamager = KingDamager

function KingDamager:init()
	Buff.init(self)
	self.revivePersists = true
end

function KingDamager:act(): boolean
	if self.target.alignment ~= J.Char.Alignment.ENEMY then
		self:detach()
	end
	self:spend(J.Actor.TICK)
	return true
end

function KingDamager:detach()
	Buff.detach(self)
	for _, m in J.Dungeon.level.mobs do
		if Class.isA(m, DwarfKing) then
			local damage = m.HT // (if strongerBosses() then 18 else 12)
			m:damage(damage, self)
		end
	end
end

-- ---------- DwarfKing.DKBarrior (public static, a Barrier) ----------

local Barrier = J.Barrier
local DKBarrior = Class.new(PREFIX .. "DKBarrior", Barrier)
DwarfKing.DKBarrior = DKBarrior

function DKBarrior:act(): boolean
	self:incShield()
	return Barrier.act(self)
end

function DKBarrior:icon(): number
	return J.BuffIndicator.NONE
end

return DwarfKing
