-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/YogDzewa.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Larva, YogRipper, YogEye and YogScorpio (`YogDzewa.Larva` and so
-- on). The private static getPairedFist and the private findFist are local functions. The
-- HashSet<Char> of chars a beam hits iterates in insertion order (docs/PORTING.md section 4), where
-- the original's is identity-hash order: it only decides the order of the hit and damage draws when
-- a beam passes more than one char. Checked against the compiled original by
-- tests/spec/halls_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local YogDzewa = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogDzewa", Mob)

local MIN_ABILITY_CD = 10
local MAX_ABILITY_CD = 15

local MIN_SUMMON_CD = 10
local MAX_SUMMON_CD = 15

local function getPairedFist(fist: any): any
	local YogFist = J.YogFist
	if fist == YogFist.BurningFist then
		return YogFist.SoiledFist
	end
	if fist == YogFist.SoiledFist then
		return YogFist.BurningFist
	end
	if fist == YogFist.RottingFist then
		return YogFist.RustedFist
	end
	if fist == YogFist.RustedFist then
		return YogFist.RottingFist
	end
	if fist == YogFist.BrightFist then
		return YogFist.DarkFist
	end
	if fist == YogFist.DarkFist then
		return YogFist.BrightFist
	end
	return nil
end

function YogDzewa:init()
	Mob.init(self)
	local Property = J.Char.Property
	local Random, Dungeon, Statistics = J.Random, J.Dungeon, J.Statistics
	local ArrayList = J.ArrayList
	self.spriteClass = J.YogSprite

	self.HT = 1000
	self.HP = self.HT

	self.EXP = 50

	--so that allies can attack it. States are never actually used.
	self.state = self.HUNTING

	self.viewDistance = 12

	self._properties:add(Property.BOSS)
	self._properties:add(Property.IMMOVABLE)
	self._properties:add(Property.DEMONIC)
	self._properties:add(Property.STATIC)

	self.phase = 0

	self.abilityCooldown = 0
	self.summonCooldown = 0

	self.fistSummons = Class.make(ArrayList)
	self.challengeSummons = Class.make(ArrayList)
	do
		local YogFist, Long = J.YogFist, J.Long
		local fistSummons, challengeSummons = self.fistSummons, self.challengeSummons
		--offset seed slightly to avoid output patterns
		local seed = Dungeon.seedCurDepth()
		Random.pushGenerator(Long.box(Long.add(seed.hi, seed.lo, 0, 1)))
		fistSummons:add(if Random.Int(2) == 0 then YogFist.BurningFist else YogFist.SoiledFist)
		fistSummons:add(if Random.Int(2) == 0 then YogFist.RottingFist else YogFist.RustedFist)
		fistSummons:add(if Random.Int(2) == 0 then YogFist.BrightFist else YogFist.DarkFist)
		Random.shuffleList(fistSummons)
		--randomly place challenge summons so that two fists of a pair can never spawn together
		if Random.Int(2) == 0 then
			challengeSummons:add(getPairedFist(fistSummons:get(1)))
			challengeSummons:add(getPairedFist(fistSummons:get(2)))
			challengeSummons:add(getPairedFist(fistSummons:get(0)))
		else
			challengeSummons:add(getPairedFist(fistSummons:get(2)))
			challengeSummons:add(getPairedFist(fistSummons:get(0)))
			challengeSummons:add(getPairedFist(fistSummons:get(1)))
		end
		Random.popGenerator()
	end

	self.regularSummons = Class.make(ArrayList)
	do
		local regularSummons = self.regularSummons
		if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
			for i = 0, 5 do
				if i >= 4 then
					regularSummons:add(YogDzewa.YogRipper)
				elseif i >= Statistics.spawnersAlive then
					regularSummons:add(YogDzewa.Larva)
				else
					regularSummons:add(if i % 2 == 0 then YogDzewa.YogEye else YogDzewa.YogScorpio)
				end
			end
		else
			for i = 0, 3 do
				if i >= Statistics.spawnersAlive then
					regularSummons:add(YogDzewa.Larva)
				else
					regularSummons:add(YogDzewa.YogRipper)
				end
			end
		end
		Random.shuffleList(regularSummons)
	end

	self.targetedCells = Class.make(ArrayList)
end

function YogDzewa:attackSkill(_target: any): number
	return J.Char.INFINITE_ACCURACY
end

local function findFist(): any
	local YogFist = J.YogFist
	for _, c in J.Actor.chars() do
		if Class.isA(c, YogFist) then
			return c
		end
	end
	return nil
end

-- the beams aimed last turn, fired now: part of act()
local function fireBeams(self: any)
	local Dungeon, Actor, Random, Statistics = J.Dungeon, J.Actor, J.Random, J.Statistics
	local Ballistica = J.Ballistica
	local terrainAffected = false
	local affected = Class.make(J.HashSet)
	for _, i in self.targetedCells do
		local b = Class.make(Ballistica, self.pos, i, Ballistica.WONT_STOP)
		--shoot beams
		self.sprite.parent:add(
			Class.make(J.Beam.DeathRay, self.sprite:center(), J.DungeonTilemap.raisedTileCenterToWorld(b.collisionPos))
		)
		for _, p in b.path do
			local ch = Actor.findChar(p)
			if ch ~= nil and (ch.alignment ~= self.alignment or Class.isA(ch, J.Bee)) then
				affected:add(ch)
			end
			if Dungeon.level.flamable[p] then
				Dungeon.level:destroy(p)
				J.GameScene.updateMap(p)
				terrainAffected = true
			end
		end
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.RAY)
	if terrainAffected then
		Dungeon.observe()
	end
	J.Invisibility.dispel(self)
	for _, ch in affected do
		if ch == Dungeon.hero then
			Statistics.bossScores[4] -= 500
		end

		if J.Char.hit(self, ch, true) then
			if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
				ch:damage(Random.NormalIntRange(30, 50), Class.make(J.Eye.DeathGaze))
			else
				ch:damage(Random.NormalIntRange(20, 30), Class.make(J.Eye.DeathGaze))
			end
			if Dungeon.level.heroFOV[self.pos] then
				ch.sprite:flash()
				J.CellEmitter.center(self.pos):burst(J.PurpleParticle.BURST, Random.IntRange(1, 2))
			end
			if not ch:isAlive() and ch == Dungeon.hero then
				J.Badges.validateDeathFromEnemyMagic()
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(J.Char, "kill", self:name()))
			end
		else
			ch.sprite:showStatus(J.CharSprite.NEUTRAL, ch:defenseVerb())
		end
	end
	self.targetedCells:clear()
end

-- the beams aimed this turn, to fire on the next: part of act()
local function aimBeams(self: any)
	local Dungeon, Random, PathFinder = J.Dungeon, J.Random, J.PathFinder
	local Ballistica = J.Ballistica
	local hero = Dungeon.hero

	local beams = 1 + (self.HT - self.HP) // 400
	local affectedCells = Class.make(J.HashSet)
	for i = 0, beams - 1 do
		local targetPos = hero.pos
		if i ~= 0 then
			repeat
				targetPos = hero.pos + PathFinder.NEIGHBOURS8[Random.Int(8)]
			until not (
					Dungeon.level:trueDistance(self.pos, hero.pos) > Dungeon.level:trueDistance(self.pos, targetPos)
				)
		end
		self.targetedCells:add(targetPos)
		local b = Class.make(Ballistica, self.pos, targetPos, Ballistica.WONT_STOP)
		affectedCells:addAll(b.path)
	end

	--remove one beam if multiple shots would cause every cell next to the hero to be targeted
	local allAdjTargeted = true
	for _, i in PathFinder.NEIGHBOURS9 do
		if not affectedCells:contains(hero.pos + i) and Dungeon.level.passable[hero.pos + i] then
			allAdjTargeted = false
			break
		end
	end
	if allAdjTargeted then
		self.targetedCells:removeAt(self.targetedCells:size() - 1)
	end

	--don't want to overly punish players with slow move or attack speed
	local TICK = J.Actor.TICK
	local delay = J.GameMath.gate(TICK, math.ceil(hero:cooldown()), 3 * TICK)

	for _, i in self.targetedCells do
		local b = Class.make(Ballistica, self.pos, i, Ballistica.WONT_STOP)
		for _, p in b.path do
			J.GameScene.targetedCell(p, delay)
			affectedCells:add(p)
		end
	end

	self:spend(delay)
	hero:interrupt()

	self.abilityCooldown = f32(self.abilityCooldown + Random.NormalFloat(MIN_ABILITY_CD, MAX_ABILITY_CD))
	self.abilityCooldown = f32(self.abilityCooldown - (self.phase - 1))
end

function YogDzewa:act(): boolean
	local Dungeon, Actor, Random, PathFinder = J.Dungeon, J.Actor, J.Random, J.PathFinder
	--char logic
	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = JArray.new(Dungeon.level:length(), false)
	end
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)

	self:throwItems()

	self.sprite:hideAlert()
	self.sprite:hideLost()

	--mob logic
	self.enemy = self:chooseEnemy()

	self.enemySeen = self.enemy ~= nil
		and self.enemy:isAlive()
		and self.fieldOfView[self.enemy.pos]
		and self.enemy.invisible <= 0
	--end of char/mob logic

	if self.phase == 0 then
		if Dungeon.hero.viewDistance >= Dungeon.level:distance(self.pos, Dungeon.hero.pos) then
			Dungeon.observe()
		end
		if Dungeon.level.heroFOV[self.pos] then
			self:notice()
		end
	end

	if self.phase == 0 then
		self:spend(Actor.TICK)
		return true
	else
		--delay fire on a rooted hero
		if not self.targetedCells:isEmpty() and not Dungeon.hero.rooted then
			fireBeams(self)
		end

		if self.abilityCooldown <= 0 then
			aimBeams(self)
		else
			self:spend(Actor.TICK)
		end

		while self.summonCooldown <= 0 do
			local cls = self.regularSummons:removeAt(0)
			local summon = J.Reflection.newInstance(cls)
			self.regularSummons:add(cls)

			local hero = Dungeon.hero
			local spawnPos = -1
			for _, i in PathFinder.NEIGHBOURS8 do
				if Actor.findChar(self.pos + i) == nil then
					if
						spawnPos == -1
						or Dungeon.level:trueDistance(hero.pos, spawnPos)
							> Dungeon.level:trueDistance(hero.pos, self.pos + i)
					then
						spawnPos = self.pos + i
					end
				end
			end

			--if no other valid spawn spots exist, try to kill an adjacent sheep to spawn anyway
			if spawnPos == -1 then
				for _, i in PathFinder.NEIGHBOURS8 do
					if Class.isA(Actor.findChar(self.pos + i), J.Sheep) then
						if
							spawnPos == -1
							or Dungeon.level:trueDistance(hero.pos, spawnPos)
								> Dungeon.level:trueDistance(hero.pos, self.pos + i)
						then
							spawnPos = self.pos + i
						end
					end
				end
				if spawnPos ~= -1 then
					Actor.findChar(spawnPos):die(nil)
				end
			end

			if spawnPos ~= -1 then
				summon.pos = spawnPos
				J.GameScene.add(summon)
				Actor.add(Class.make(J.Pushing, summon, self.pos, summon.pos))
				summon:beckon(hero.pos)
				Dungeon.level:occupyCell(summon)

				self.summonCooldown = f32(self.summonCooldown + Random.NormalFloat(MIN_SUMMON_CD, MAX_SUMMON_CD))
				self.summonCooldown = f32(self.summonCooldown - (self.phase - 1))
				if findFist() ~= nil then
					self.summonCooldown = f32(self.summonCooldown + (MIN_SUMMON_CD - (self.phase - 1)))
				end
			else
				break
			end
		end
	end

	if self.summonCooldown > 0 then
		self.summonCooldown = f32(self.summonCooldown - 1)
	end
	if self.abilityCooldown > 0 then
		self.abilityCooldown = f32(self.abilityCooldown - 1)
	end

	--extra fast abilities and summons at the final 100 HP
	if self.phase == 5 and self.abilityCooldown > 2 then
		self.abilityCooldown = 2
	end
	if self.phase == 5 and self.summonCooldown > 3 then
		self.summonCooldown = 3
	end

	return true
end

function YogDzewa:processFistDeath()
	--normally Yog has no logic when a fist dies specifically
	--but the very last fist to die does trigger the final phase
	if self.phase == 4 and findFist() == nil then
		self:yell(J.Messages.get(self, "hope"))
		self.summonCooldown = -15 --summon a burst of minions!
		self.phase = 5
		J.BossHealthBar.bleed(true)
		J.Game.runOnRenderThread(function()
			local Music = J.Music
			Music.INSTANCE:fadeOut(f32(0.5), function()
				Music.INSTANCE:play(J.Assets.Music.HALLS_BOSS_FINALE, true)
			end)
		end)
	end
end

function YogDzewa:isAlive(): boolean
	return Mob.isAlive(self) or self.phase ~= 5
end

function YogDzewa:isInvulnerable(effect: any): boolean
	return self.phase == 0 or findFist() ~= nil or Mob.isInvulnerable(self, effect)
end

function YogDzewa:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local preHP = self.HP
	Mob.damage(self, dmg, src)

	if self.phase == 0 or findFist() ~= nil then
		return
	end

	if self.phase < 4 then
		self.HP = math.max(self.HP, self.HT - 300 * self.phase)
	elseif self.phase == 4 then
		self.HP = math.max(self.HP, 100)
	end
	local dmgTaken = preHP - self.HP

	if dmgTaken > 0 then
		self.abilityCooldown = f32(self.abilityCooldown - f32(dmgTaken / 10))
		self.summonCooldown = f32(self.summonCooldown - f32(dmgTaken / 10))
	end

	if self.phase < 4 and self.HP <= self.HT - 300 * self.phase then
		self.phase += 1

		self:updateVisibility(Dungeon.level)
		J.GLog.n(J.Messages.get(self, "darkness"))
		self.sprite:showStatus(J.CharSprite.POSITIVE, J.Messages.get(self, "invulnerable"))

		self:addFist(J.Reflection.newInstance(self.fistSummons:removeAt(0)))

		if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
			self:addFist(J.Reflection.newInstance(self.challengeSummons:removeAt(0)))
		end

		local CellEmitter, ShadowParticle = J.CellEmitter, J.ShadowParticle
		CellEmitter.get(Dungeon.level:exit() - 1):burst(ShadowParticle.UP, 25)
		CellEmitter.get(Dungeon.level:exit()):burst(ShadowParticle.UP, 100)
		CellEmitter.get(Dungeon.level:exit() + 1):burst(ShadowParticle.UP, 25)

		if self.abilityCooldown < 5 then
			self.abilityCooldown = 5
		end
		if self.summonCooldown < 5 then
			self.summonCooldown = 5
		end
	end

	local lock = Dungeon.hero:buff(J.LockedFloor)
	if lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
		if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
			lock:addTime(f32(dmgTaken / 3))
		else
			lock:addTime(f32(dmgTaken / 2))
		end
	end
end

function YogDzewa:addFist(fist: any)
	local Dungeon, Actor = J.Dungeon, J.Actor
	local Sheep = J.Sheep
	fist.pos = Dungeon.level:exit()

	local CellEmitter, ShadowParticle = J.CellEmitter, J.ShadowParticle
	CellEmitter.get(Dungeon.level:exit() - 1):burst(ShadowParticle.UP, 25)
	CellEmitter.get(Dungeon.level:exit()):burst(ShadowParticle.UP, 100)
	CellEmitter.get(Dungeon.level:exit() + 1):burst(ShadowParticle.UP, 25)

	if self.abilityCooldown < 5 then
		self.abilityCooldown = 5
	end
	if self.summonCooldown < 5 then
		self.summonCooldown = 5
	end

	local targetPos = Dungeon.level:exit() + Dungeon.level:width()
	-- the first and last branches place the fist alike, as the original's do
	-- selene: allow(if_same_then_else)
	if
		not Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES)
		and (Actor.findChar(targetPos) == nil or Class.isA(Actor.findChar(targetPos), Sheep))
	then
		fist.pos = targetPos
	elseif Actor.findChar(targetPos - 1) == nil or Class.isA(Actor.findChar(targetPos - 1), Sheep) then
		fist.pos = targetPos - 1
	elseif Actor.findChar(targetPos + 1) == nil or Class.isA(Actor.findChar(targetPos + 1), Sheep) then
		fist.pos = targetPos + 1
	elseif Actor.findChar(targetPos) == nil or Class.isA(Actor.findChar(targetPos), Sheep) then
		fist.pos = targetPos
	end

	if Class.isA(Actor.findChar(fist.pos), Sheep) then
		Actor.findChar(fist.pos):die(nil)
	end

	J.GameScene.add(fist, 4)
	Actor.add(Class.make(J.Pushing, fist, Dungeon.level:exit(), fist.pos))
	Dungeon.level:occupyCell(fist)
end

function YogDzewa:updateVisibility(level: any)
	local Dungeon = J.Dungeon
	local viewDistance = 4
	if self.phase > 1 and self:isAlive() then
		viewDistance = math.max(4 - (self.phase - 1), 1)
	end
	if Dungeon.isChallenged(J.Challenges.DARKNESS) then
		viewDistance = math.min(viewDistance, 2)
	end
	level.viewDistance = viewDistance
	if Dungeon.hero ~= nil then
		if Dungeon.hero:buff(J.Light) == nil then
			Dungeon.hero.viewDistance = level.viewDistance
		end
		Dungeon.observe()
	end
end

function YogDzewa:beckon(_cell: number) end

function YogDzewa:clearEnemy()
	--do nothing
end

-- ch instanceof Larva || YogRipper || YogEye || YogScorpio
local function isMinion(ch: any): boolean
	return Class.isA(ch, YogDzewa.Larva)
		or Class.isA(ch, YogDzewa.YogRipper)
		or Class.isA(ch, YogDzewa.YogEye)
		or Class.isA(ch, YogDzewa.YogScorpio)
end

function YogDzewa:aggro(ch: any)
	local Dungeon = J.Dungeon
	if ch ~= nil and ch.alignment ~= self.alignment or not isMinion(ch) then
		for _, mob in Dungeon.level.mobs:clone() do
			if
				mob ~= ch
				and Dungeon.level:distance(self.pos, mob.pos) <= 4
				and mob.alignment == self.alignment
				and isMinion(mob)
			then
				mob:aggro(ch)
			end
		end
	end
end

function YogDzewa:die(cause: any)
	local Dungeon, Statistics, Badges = J.Dungeon, J.Statistics, J.Badges
	local Bestiary = J.Bestiary

	Bestiary.skipCountingEncounters = true
	for _, mob in Dungeon.level.mobs:clone() do
		if isMinion(mob) then
			mob:die(cause)
		end
	end
	Bestiary.skipCountingEncounters = false

	self:updateVisibility(Dungeon.level)

	J.GameScene.bossSlain()

	if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) and Statistics.spawnersAlive == 4 then
		Badges.validateBossChallengeCompleted()
	else
		Statistics.qualifiedForBossChallengeBadge = false
	end
	Statistics.bossScores[4] += 5000 + 1250 * Statistics.spawnersAlive

	Badges.validateTakingTheMick(cause)

	Dungeon.level:unseal()
	Mob.die(self, cause)

	self:yell(J.Messages.get(self, "defeated"))
end

function YogDzewa:notice()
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
		J.Game.runOnRenderThread(function()
			J.Music.INSTANCE:play(J.Assets.Music.HALLS_BOSS, true)
		end)
		if self.phase == 0 then
			local Random = J.Random
			self.phase = 1
			self.summonCooldown = Random.NormalFloat(MIN_SUMMON_CD, MAX_SUMMON_CD)
			self.abilityCooldown = Random.NormalFloat(MIN_ABILITY_CD, MAX_ABILITY_CD)
		end
	end
end

function YogDzewa:description(): string
	local desc = Mob.description(self)

	if J.Statistics.spawnersAlive > 0 then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_spawners")
	end

	return desc
end

local PHASE = "phase"

local ABILITY_CD = "ability_cd"
local SUMMON_CD = "summon_cd"

local FIST_SUMMONS = "fist_summons"
local REGULAR_SUMMONS = "regular_summons"
local CHALLENGE_SUMMONS = "challenges_summons"

local TARGETED_CELLS = "targeted_cells"

function YogDzewa:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(PHASE, self.phase)

	bundle:put(ABILITY_CD, self.abilityCooldown)
	bundle:put(SUMMON_CD, self.summonCooldown)

	bundle:put(FIST_SUMMONS, self.fistSummons:toArray())
	bundle:put(CHALLENGE_SUMMONS, self.challengeSummons:toArray())
	bundle:put(REGULAR_SUMMONS, self.regularSummons:toArray())

	local bundleArr = JArray.new(self.targetedCells:size(), 0)
	for i = 0, self.targetedCells:size() - 1 do
		bundleArr[i] = self.targetedCells:get(i)
	end
	bundle:put(TARGETED_CELLS, bundleArr)
end

-- Collections.addAll(list, array): the varargs given the array, every element added in order
local function addAllOf(list: any, array: any)
	for _, c in array do
		list:add(c)
	end
end

function YogDzewa:restoreFromBundle(bundle: any)
	local BossHealthBar = J.BossHealthBar
	Mob.restoreFromBundle(self, bundle)
	self.phase = bundle:getInt(PHASE)
	if self.phase ~= 0 then
		BossHealthBar.assignBoss(self)
		if self.phase == 5 then
			BossHealthBar.bleed(true)
		end
	end

	self.abilityCooldown = bundle:getFloat(ABILITY_CD)
	self.summonCooldown = bundle:getFloat(SUMMON_CD)

	self.fistSummons:clear()
	addAllOf(self.fistSummons, bundle:getClassArray(FIST_SUMMONS))
	self.challengeSummons:clear()
	addAllOf(self.challengeSummons, bundle:getClassArray(CHALLENGE_SUMMONS))
	self.regularSummons:clear()
	addAllOf(self.regularSummons, bundle:getClassArray(REGULAR_SUMMONS))

	for _, i in bundle:getIntArray(TARGETED_CELLS) do
		self.targetedCells:add(i)
	end
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.YogDzewa$"

-- ---------- YogDzewa.Larva (public static, a Mob) ----------

local Larva = Class.new(PREFIX .. "Larva", Mob)
YogDzewa.Larva = Larva

function Larva:init()
	Mob.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.LarvaSprite

	self.HT = 20
	self.HP = self.HT
	self._defenseSkill = 12
	self.viewDistance = J.Light.DISTANCE

	self.EXP = 5
	self.maxLvl = -2

	self._properties:add(Property.DEMONIC)
	self._properties:add(Property.BOSS_MINION)
end

function Larva:attackSkill(_target: any): number
	return 30
end

function Larva:damageRoll(): number
	return J.Random.NormalIntRange(15, 25)
end

function Larva:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 4)
end

-- ---------- YogDzewa.YogRipper, YogEye, YogScorpio (public static) ----------
--used so death to yog's ripper demons have their own rankings description

-- a minion subclass: the superclass with maxLvl -2 and BOSS_MINION
local function minion(name: string, super: any): any
	local cls = Class.new(PREFIX .. name, super)
	function cls:init()
		super.init(self)
		self.maxLvl = -2
		self._properties:add(J.Char.Property.BOSS_MINION)
	end
	return cls
end

YogDzewa.YogRipper = minion("YogRipper", J.RipperDemon)
YogDzewa.YogEye = minion("YogEye", J.Eye)
YogDzewa.YogScorpio = minion("YogScorpio", J.Scorpio)

return YogDzewa
