-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollGeomancer.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Boulder (an Item), GnollRockFall (a DelayedRockFall) and
-- RockArmor (a ShieldBuff). Its private inner Sleeping and Hunting are `GnollGeomancer.Sleeping`
-- and `GnollGeomancer.Hunting`, holding their mob as `mob` (Mob.luau's header). The private
-- statics `rocksInFlight` and `knockedChars` are locals of the module; the anonymous Callbacks are
-- functions. Checked against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local GnollGeomancer = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollGeomancer", Mob)

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollGeomancer$"

local Sleeping = Class.inner(Class.new(PREFIX .. "Sleeping", Mob.Sleeping))
GnollGeomancer.Sleeping = Sleeping
local Hunting = Class.inner(Class.new(PREFIX .. "Hunting", Mob.Hunting))
GnollGeomancer.Hunting = Hunting

function GnollGeomancer:init()
	Mob.init(self)
	self.HT = 150
	self.HP = self.HT
	self.spriteClass = J.GnollGeomancerSprite

	self.EXP = 20

	--acts after other mobs, just like sappers
	self._actPriority = J.Actor.MOB_PRIO - 1

	self.SLEEPING = Class.make(Sleeping, self)
	self.HUNTING = Class.make(Hunting, self)
	self.state = self.SLEEPING

	--FOV is used to attack hero when they are in open space created by geomancer
	-- but geomancer will lose sight and stop attacking if the hero flees behind walls.
	-- Because of this geomancer can see through high grass and shrouding fod
	self.viewDistance = 12

	self._properties:add(J.Char.Property.BOSS)
	self._properties:add(J.Char.Property.IMMOVABLE) --moves itself via ability, otherwise is static

	self.abilityCooldown = J.Random.NormalIntRange(3, 5)
	self.lastAbilityWasRockfall = false

	self.throwingRocksFromPos = nil :: any
	self.throwingRockToPos = -1 --only need 1 to pos, it's always the same.

	self.sapperID = -1
	self.sapperSpawns = nil :: any

	self.hits = 0

	self.inFinalBracket = false
end

function GnollGeomancer:act(): boolean
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	if self.sapperSpawns == nil then
		self.sapperSpawns = J.JArray.new(3, 0)
		local i = 0
		for _, m in Dungeon.level.mobs do
			if Class.isA(m, J.GnollSapper) then
				self.sapperSpawns[i] = m.spawnPos
				i += 1
			end
			if i == 3 then
				break
			end
		end
	end

	if self.throwingRocksFromPos ~= nil then
		local attacked = false
		for _, rock in self.throwingRocksFromPos do
			if rock ~= -1 and Dungeon.level.map[rock] == Terrain.MINE_BOULDER then
				attacked = true
				GnollGeomancer.doRockThrowAttack(self, rock, self.throwingRockToPos)
			end
		end

		self.throwingRocksFromPos = nil
		self.throwingRockToPos = -1

		self:spend(J.Actor.TICK)
		return not attacked
	else
		return Mob.act(self)
	end
end

function GnollGeomancer:isInvulnerable(effect: any): boolean
	return Mob.isInvulnerable(self, effect)
		or (self:buff(GnollGeomancer.RockArmor) ~= nil and effect ~= J.Pickaxe)
		or self:hasSapper()
end

function GnollGeomancer:add(buff: any): boolean
	--immune to buffs and debuff (except its own buffs) while sleeping
	if
		self.state == self.SLEEPING
		and not (Class.isA(buff, GnollGeomancer.RockArmor) or Class.isA(buff, J.DelayedRockFall))
	then
		return false
	else
		return Mob.add(self, buff)
	end
end

function GnollGeomancer:damageRoll(): number
	return J.Random.NormalIntRange(3, 6)
end

function GnollGeomancer:attackSkill(_target: any): number
	return 20
end

function GnollGeomancer:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 6)
end

function GnollGeomancer:reset(): boolean
	return true
end

function GnollGeomancer:spawningWeight(): number
	return 0
end

function GnollGeomancer:heroShouldInteract(): boolean
	return Mob.heroShouldInteract(self) or self:buff(GnollGeomancer.RockArmor) ~= nil
end

function GnollGeomancer:getCloser(_target: number): boolean
	return false
end

function GnollGeomancer:getFurther(_target: number): boolean
	return false
end

function GnollGeomancer:interact(c: any): boolean
	local Dungeon = J.Dungeon
	local RockArmor = GnollGeomancer.RockArmor
	if c ~= Dungeon.hero or self:buff(RockArmor) == nil then
		return Mob.interact(self, c)
	else
		local p = Dungeon.hero.belongings:getItem(J.Pickaxe)

		if p == nil then
			return true
		end

		Dungeon.hero.sprite:attack(self.pos, function()
			local GLog, Messages = J.GLog, J.Messages
			--does its own special damage calculation that's only influenced by pickaxe level and augment
			--we pretend the geomancer is the owner here so that properties like hero str or or other equipment do not factor in
			local dmg = p:damageRoll(self)

			local wasSleeping = self.state == self.SLEEPING

			--ensure we don't do enough damage to break the armor at the start
			if wasSleeping then
				dmg = math.min(dmg, 15)
			end

			dmg = math.min(dmg, self:buff(RockArmor):shielding())

			self:damage(dmg, p)
			self.sprite:bloodBurstA(Dungeon.hero.sprite:center(), dmg)
			self.sprite:flash()

			self.hits += 1
			if self.hits == 1 then
				GLog.w(Messages.get(self, "warning"))
			end
			if self.hits == 3 then
				GLog.n(Messages.get(self, "alert"))
				wasSleeping = false
				self:spend(J.Actor.TICK)
				self.sprite:idle()

				self:carveRockAndDash()

				self.state = self.HUNTING
				self.enemy = Dungeon.hero
				J.BossHealthBar.assignBoss(self)

				for _, m in Dungeon.level.mobs do
					if Class.isA(m, J.GnollGuard) then
						m:aggro(Dungeon.hero)
						if not m:hasSapper() then
							m:beckon(self.pos)
						end
					elseif Class.isA(m, J.GnollSapper) then
						m:aggro(Dungeon.hero)
					end
				end
			end

			if wasSleeping then
				self.state = self.SLEEPING
				self.alerted = false
			end

			if self:buff(RockArmor) == nil then
				J.Splash.around(self.sprite, 0x555555, 30)
				self.sprite:idle()
			end

			J.Sample.INSTANCE:play(J.Assets.Sounds.MINE, 1, J.Random.Float(f32(0.85), f32(1.15)))
			J.Invisibility.dispel(Dungeon.hero)
			Dungeon.hero:spendAndNext(p:delayFactor(self))
		end)

		return false
	end
end

function GnollGeomancer:damage(dmg: number, src: any)
	local hpBracket = self.HT // 3

	local curbracket = Jm.idiv(self.HP, hpBracket)
	if curbracket == 3 then
		curbracket -= 1 --full HP isn't its own bracket
	end

	self.inFinalBracket = curbracket == 0

	Mob.damage(self, dmg, src)

	-- int -= float: the float difference, cast back to int
	self.abilityCooldown = Jm.toInt(f32(self.abilityCooldown - f32(dmg / f32(10))))

	local newBracket = Jm.idiv(self.HP, hpBracket)
	if newBracket == 3 then
		newBracket -= 1 --full HP isn't its own bracket
	end

	if newBracket ~= curbracket then
		--cannot be hit through multiple brackets at a time
		if self.HP <= (curbracket - 1) * hpBracket then
			self.HP = (curbracket - 1) * hpBracket + 1
		end

		J.BossHealthBar.bleed(newBracket <= 0)

		self:carveRockAndDash()
		J.Buff.affect(self, GnollGeomancer.RockArmor):setShield(25)
	end
end

function GnollGeomancer:isAlive(): boolean
	--cannot die until final HP bracket, regardless of incoming dmg
	return Mob.isAlive(self) or not self.inFinalBracket
end

function GnollGeomancer:linkSapper(sapper: any)
	self.sapperID = sapper:id()
	if Class.isA(self.sprite, J.GnollGeomancerSprite) then
		self.sprite:setupArmor()
	end
end

function GnollGeomancer:hasSapper(): boolean
	local Actor = J.Actor
	return self.sapperID ~= -1
		and Class.isA(Actor.findById(self.sapperID), J.GnollSapper)
		and Actor.findById(self.sapperID):isAlive()
end

function GnollGeomancer:loseSapper()
	if self.sapperID ~= -1 then
		self.sapperID = -1
		if Class.isA(self.sprite, J.GnollGeomancerSprite) then
			self.sprite:loseArmor()
		end
	end
end

-- private ArrayList<Integer> spreadDiamondAOE(ArrayList<Integer> currentCells)
local function spreadDiamondAOE(currentCells: any): any
	local Dungeon = J.Dungeon
	local spreadCells = Class.make(J.ArrayList)
	for _, i in currentCells do
		for _, j in J.PathFinder.NEIGHBOURS4 do
			if
				Dungeon.level:insideMap(i + j)
				and not spreadCells:contains(i + j)
				and not currentCells:contains(i + j)
			then
				spreadCells:add(i + j)
			end
		end
	end
	return spreadCells
end

-- private void carveRockAndDash()
function GnollGeomancer:carveRockAndDash()
	local Dungeon, Terrain, Actor = J.Dungeon, J.Terrain, J.Actor
	local Random, Ballistica, PathFinder = J.Random, J.Ballistica, J.PathFinder
	local GnollSapper = J.GnollSapper
	local level = Dungeon.level
	local sapperSpawns = self.sapperSpawns

	--aim for closest sapper, preferring living ones within 16 tiles
	local closestSapperPos = -1
	local closestisAlive = false
	for i = 0, sapperSpawns.length - 1 do
		if sapperSpawns[i] == -1 then
			continue
		end

		if closestSapperPos == -1 then
			closestSapperPos = sapperSpawns[i]
			for _, m in level.mobs do
				if Class.isA(m, GnollSapper) and m.spawnPos == closestSapperPos then
					closestisAlive = true
					break
				end
			end
			continue
		end

		local sapperAlive = false
		for _, m in level.mobs do
			if Class.isA(m, GnollSapper) and m.spawnPos == sapperSpawns[i] then
				sapperAlive = true
				break
			end
		end

		if
			(sapperAlive and not closestisAlive and level:distance(self.pos, sapperSpawns[i]) <= 16)
			or level:trueDistance(self.pos, sapperSpawns[i]) < level:trueDistance(self.pos, closestSapperPos)
		then
			closestSapperPos = sapperSpawns[i]
			closestisAlive = sapperAlive
		end
	end

	local dashPos = closestSapperPos

	--can only dash 3 times
	if dashPos == -1 then
		return
	end

	--if spawn pos is more than 12 tiles away, get as close as possible
	local path = Class.make(Ballistica, self.pos, dashPos, Ballistica.STOP_TARGET)

	if path.dist > 12 then
		dashPos = path.path:get(12)
	end

	if Actor.findChar(dashPos) ~= nil or level.traps:get(dashPos) ~= nil then
		local candidates = Class.make(J.ArrayList)
		for _, i in PathFinder.NEIGHBOURS8 do
			if Actor.findChar(dashPos + i) == nil and level.traps:get(dashPos + i) == nil then
				candidates:add(dashPos + i)
			end
		end
		if not candidates:isEmpty() then
			dashPos = Random.element(candidates)
		end
	end

	for i = 0, sapperSpawns.length - 1 do
		if sapperSpawns[i] == closestSapperPos then
			sapperSpawns[i] = -1
		end
	end

	path = Class.make(Ballistica, self.pos, dashPos, Ballistica.STOP_TARGET)

	local cells = Class.make(J.ArrayList, path:subPath(0, path.dist))
	cells:addAll(spreadDiamondAOE(cells))
	cells:addAll(spreadDiamondAOE(cells))
	cells:addAll(spreadDiamondAOE(cells))

	local exteriorCells = spreadDiamondAOE(cells)

	local Speck = J.Speck
	for _, i in cells do
		if level.map[i] == Terrain.WALL_DECO then
			level:drop(Class.make(J.DarkGold), i).sprite:drop()
			level.map[i] = Terrain.EMPTY_DECO
		elseif level.solid[i] then
			if Random.Int(3) == 0 then
				level.map[i] = Terrain.MINE_BOULDER
			else
				level.map[i] = Terrain.EMPTY_DECO
			end
		elseif level.map[i] == Terrain.HIGH_GRASS or level.map[i] == Terrain.FURROWED_GRASS then
			level.map[i] = Terrain.GRASS
		end
		J.CellEmitter.get(i - level:width()):start(Speck.factory(Speck.ROCK), f32(0.07), 10)
	end
	for _, i in exteriorCells do
		if
			not level.solid[i]
			and level.map[i] ~= Terrain.EMPTY_SP
			and not level:adjacent(i, level:entrance())
			and level.traps:get(i) == nil
			and level.plants:get(i) == nil
			and Actor.findChar(i) == nil
		then
			level.map[i] = Terrain.MINE_BOULDER
		end
	end
	if level.solid[dashPos] then
		level.map[dashPos] = Terrain.EMPTY_DECO
	end
	--we potentially update a lot of cells, so might as well just reset properties instead of incrementally updating
	level:buildFlagMaps()
	level:cleanWalls()
	J.GameScene.updateMap()
	J.GameScene.updateFog()
	Dungeon.observe()

	J.PixelScene.shake(3, f32(0.7))
	J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)

	local oldpos = self.pos
	self.pos = dashPos
	self:spend(Actor.TICK)
	self.abilityCooldown = 1
	Actor.add(Class.make(J.Pushing, self, oldpos, self.pos))

	if closestisAlive then
		local closest = nil
		for _, m in level.mobs do
			if Class.isA(m, GnollSapper) and m.spawnPos == closestSapperPos then
				closest = m
				break
			end
		end
		if closest ~= nil then
			local guard = closest:getPartner()
			closest:linkPartner(self)
			--moves sapper and its guard toward geomancer if it is too far away
			if level:distance(closest.pos, dashPos) > 3 then
				local candidates = Class.make(J.ArrayList)
				for _, i in PathFinder.NEIGHBOURS8 do
					if
						not level.solid[dashPos + i]
						and level.traps:get(dashPos + i) == nil
						and level.plants:get(dashPos + i) == nil
						and Actor.findChar(dashPos + i) == nil
					then
						candidates:add(dashPos + i)
					end
				end

				if not candidates:isEmpty() then
					local ScrollOfTeleportation = J.ScrollOfTeleportation
					local newSapperPos = Random.element(candidates)
					ScrollOfTeleportation.appear(closest, newSapperPos)
					closest.spawnPos = newSapperPos
					candidates:remove(newSapperPos)

					if Class.isA(guard, J.GnollGuard) and not candidates:isEmpty() then
						ScrollOfTeleportation.appear(guard, Random.element(candidates))
					end
				end
			end
		end
	end
end

function GnollGeomancer:description(): string
	local Messages = J.Messages
	if self.state == self.SLEEPING then
		return Messages.get(self, "desc_sleeping")
	else
		local desc = Mob.description(self)
		if self:buff(GnollGeomancer.RockArmor) ~= nil then
			if self:hasSapper() then
				desc ..= "\n\n" .. Messages.get(self, "desc_armor_sapper")
			else
				desc ..= "\n\n" .. Messages.get(self, "desc_armor")
			end
		end
		return desc
	end
end

function GnollGeomancer:die(cause: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	Mob.die(self, cause)
	J.Blacksmith.Quest.beatBoss()
	J.Sample.INSTANCE:playDelayed(J.Assets.Sounds.ROCKS, f32(0.1))
	J.PixelScene.shake(3, f32(0.7))

	J.GameScene.bossSlain()
	J.Game.runOnRenderThread(function()
		local Music = J.Music
		Music.INSTANCE:fadeOut(5, function()
			Music.INSTANCE:end_()
		end)
	end)

	for i = 0, Dungeon.level:length() - 1 do
		if Dungeon.level.map[i] == Terrain.MINE_BOULDER and Dungeon.level:trueDistance(i, self.pos) <= 6 then
			J.Level.set(i, Terrain.EMPTY_DECO)
			J.GameScene.updateMap(i)
			J.Splash.at(i, 0x555555, 15)
		end
	end
end

function GnollGeomancer:beckon(cell: number)
	-- if (state == SLEEPING) do nothing, else super.beckon(cell)
	if self.state ~= self.SLEEPING then
		Mob.beckon(self, cell)
	end
end

-- ---------- GnollGeomancer.Sleeping (private inner, a Mob.Sleeping) ----------

function Sleeping:awaken(_enemyInFOV: boolean)
	--do nothing, has special awakening rules
end

-- ---------- GnollGeomancer.Hunting (private inner, a Mob.Hunting) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon, Terrain, Actor = J.Dungeon, J.Terrain, J.Actor
	local Random, GameMath, Ballistica = J.Random, J.GameMath, J.Ballistica
	local TICK = Actor.TICK
	if not enemyInFOV then
		--if we can't see our current target, try to find a new one
		mob.enemy = nil
		mob.enemy = mob:chooseEnemy()
		if mob.enemy ~= nil then
			return self:act(true, justAlerted)
		else
			--wait if we can't
			mob:spend(TICK)
			return true
		end
	else
		mob.enemySeen = true
		local enemy = mob.enemy

		--use abilities more frequently on the enemy's initial approach or if sapper is alive
		-- but only if enemy isn't stunned, to prevent stunlocking
		if
			(Dungeon.level:distance(mob.pos, enemy.pos) > 2 or mob:hasSapper())
			and mob:buff(GnollGeomancer.RockArmor) ~= nil
			and enemy:buff(J.Paralysis) == nil
		then
			mob.abilityCooldown -= 1
		end

		if mob:hasSapper() then
			Actor.findById(mob.sapperID):aggro(enemy)
		end

		-- abilityCooldown-- <= 0
		local cooldown = mob.abilityCooldown
		mob.abilityCooldown -= 1
		if cooldown <= 0 then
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
			local hpBracket = mob.HT // 3

			local curbracket = Jm.idiv(mob.HP, hpBracket)
			if curbracket == 3 then
				curbracket -= 1 --full HP isn't its own bracket
			end

			local aim = GnollGeomancer.prepRockThrowAttack(enemy, mob)
			if aim ~= nil and (targetNextToBarricade or mob.lastAbilityWasRockfall or Random.Int(2) == 0) then
				mob.lastAbilityWasRockfall = false
				mob.throwingRocksFromPos = J.JArray.of(-1, -1, -1)
				mob.throwingRockToPos = aim.collisionPos

				local delay = GameMath.gate(TICK, Jm.toInt(math.ceil(enemy:cooldown())), f32(3 * TICK))

				--do up to 3 thrown rock attacks at once, depending on HP
				for i = 0, 3 - curbracket - 1 do
					if aim == nil then
						break
					end

					mob.throwingRocksFromPos[i] = aim.sourcePos

					local warnPath = Class.make(Ballistica, aim.sourcePos, aim.collisionPos, Ballistica.STOP_SOLID)
					for _, j in warnPath:subPath(0, warnPath.dist) do
						J.GameScene.targetedCell(j, delay)
					end

					aim = GnollGeomancer.prepRockThrowAttack(enemy, mob)
				end

				Dungeon.hero:interrupt()
				mob.abilityCooldown = Random.NormalIntRange(3, 5)
				mob:spend(delay)
				return true
			elseif GnollGeomancer.prepRockFallAttack(enemy, mob, 6 - 2 * curbracket, true) then
				mob.lastAbilityWasRockfall = true
				Dungeon.hero:interrupt()
				mob:spend(GameMath.gate(TICK, Jm.toInt(math.ceil(enemy:cooldown())), f32(3 * TICK)))
				mob.abilityCooldown = Random.NormalIntRange(3, 5)
				return true
			end
		end

		--does not perform regular attacks
		mob:spend(TICK)
		return true
	end
end

--*** These methods are public static as their logic is also accessed by gnoll sappers ***

function GnollGeomancer.prepRockThrowAttack(target: any, source: any): any
	local Dungeon, Terrain, Actor, Ballistica = J.Dungeon, J.Terrain, J.Actor, J.Ballistica
	local candidateRocks = Class.make(J.ArrayList)

	for i = 0, Dungeon.level:length() - 1 do
		if source.fieldOfView[i] and Dungeon.level.map[i] == Terrain.MINE_BOULDER then
			if Class.make(Ballistica, i, target.pos, Ballistica.PROJECTILE).collisionPos == target.pos then
				candidateRocks:add(i)
			end
		end
	end

	--ignore rocks already being thrown
	for _, ch in Actor.chars() do
		if Class.isA(ch, GnollGeomancer) and ch.throwingRocksFromPos ~= nil then
			for _, i in ch.throwingRocksFromPos do
				candidateRocks:remove(i)
			end
		elseif Class.isA(ch, J.GnollSapper) then
			candidateRocks:remove(ch.throwingRockFromPos)
		end
	end

	if candidateRocks:isEmpty() then
		return nil
	else
		--throw closest rock to enemy
		local throwingFromPos = candidateRocks:get(0)
		for _, i in candidateRocks do
			if Dungeon.level:trueDistance(i, target.pos) < Dungeon.level:trueDistance(throwingFromPos, target.pos) then
				throwingFromPos = i
			end
		end
		local throwingToPos = target.pos

		return Class.make(Ballistica, throwingFromPos, throwingToPos, Ballistica.PROJECTILE)
	end
end

local rocksInFlight = 0
local knockedChars: any = nil

local function knocked(): any
	if knockedChars == nil then
		knockedChars = Class.make(J.ArrayList)
	end
	return knockedChars
end

function GnollGeomancer.doRockThrowAttack(source: any, from: number, to: number)
	local Dungeon, Actor, Ballistica = J.Dungeon, J.Actor, J.Ballistica
	local Sample, Assets = J.Sample, J.Assets

	J.Level.set(from, J.Terrain.EMPTY)
	J.GameScene.updateMap(from)
	source.sprite:attack(from, function()
		source.sprite:idle()
		--do nothing
	end)

	local rockPath = Class.make(Ballistica, from, to, Ballistica.MAGIC_BOLT)

	Sample.INSTANCE:play(Assets.Sounds.MISS)
	source.sprite.parent
		:recycle(J.MissileSprite)
		:reset(from, rockPath.collisionPos, Class.make(GnollGeomancer.Boulder), function()
			local Random = J.Random
			J.Splash.at(rockPath.collisionPos, 0x555555, 15)
			Sample.INSTANCE:play(Assets.Sounds.ROCKS)

			local ch = Actor.findChar(rockPath.collisionPos)
			if ch == Dungeon.hero then
				J.PixelScene.shake(3, f32(0.7))
			else
				J.PixelScene.shake(f32(0.5), f32(0.5))
			end

			if ch ~= nil and not Class.isA(ch, GnollGeomancer) then
				ch:damage(Random.NormalIntRange(6, 12), Class.make(GnollGeomancer.Boulder))

				if ch == Dungeon.hero then
					J.Statistics.questScores[2] -= 100
				end

				if ch:isAlive() then
					J.Buff.prolong(ch, J.Paralysis, if Class.isA(ch, J.GnollGuard) then 10 else 3)
				elseif not ch:isAlive() and ch == Dungeon.hero then
					J.Badges.validateDeathFromEnemyMagic()
					Dungeon.fail(Class.of(source))
					J.GLog.n(J.Messages.get(GnollGeomancer, "rock_kill"))
				end

				if not knocked():contains(ch) and rockPath.path:size() > rockPath.dist + 1 then
					local trajectory =
						Class.make(Ballistica, ch.pos, rockPath.path:get(rockPath.dist + 1), Ballistica.MAGIC_BOLT)
					J.WandOfBlastWave.throwChar(ch, trajectory, 1, false, false, source)
					knocked():add(ch)
				end
			elseif ch == nil then
				Dungeon.level:pressCell(rockPath.collisionPos)
			end

			rocksInFlight -= 1
			if rocksInFlight <= 0 then
				rocksInFlight = 0
				source:next()
				knocked():clear()
			end
		end)
	rocksInFlight += 1
end

-- ---------- GnollGeomancer.Boulder (public static, an Item) ----------

local Boulder = Class.new(PREFIX .. "Boulder", J.Item)
GnollGeomancer.Boulder = Boulder

function Boulder:init()
	J.Item.init(self)
	self._image = J.ItemSpriteSheet.GEO_BOULDER
end

--similar overall logic as DM-300's rock fall attack, but with more parameters
function GnollGeomancer.prepRockFallAttack(target: any, source: any, range: number, avoidBarricades: boolean): boolean
	local Dungeon, Terrain, Actor = J.Dungeon, J.Terrain, J.Actor
	local Random, PathFinder = J.Random, J.PathFinder
	local level = Dungeon.level
	local rockCenter = target.pos

	local safeCell
	repeat
		safeCell = rockCenter + PathFinder.NEIGHBOURS8[Random.Int(8)]
	until not (
			safeCell == source.pos
			or (level.solid[safeCell] and Random.Int(5) ~= 0)
			or (level.traps:containsKey(safeCell) and Random.Int(5) ~= 0)
		)

	local rockCells = Class.make(J.ArrayList)

	local start = rockCenter - level:width() * range - range
	local pos
	for y = 0, 2 * range do
		pos = start + level:width() * y
		for _ = 0, 2 * range do
			if not level:insideMap(pos) then
				pos += 1
				continue
			end
			if avoidBarricades then
				local barricade = false
				for _, j in PathFinder.NEIGHBOURS9 do
					if level.map[pos + j] == Terrain.BARRICADE or level.map[pos + j] == Terrain.ENTRANCE then
						barricade = true
					end
				end
				if barricade then
					pos += 1
					continue
				end
			end
			--add rock cell to pos, if it is not solid, isn't the safecell, and isn't where geomancer is standing
			if
				not level.solid[pos]
				and pos ~= safeCell
				and not Class.isA(Actor.findChar(pos), GnollGeomancer)
				and not (Class.isA(source, GnollGeomancer) and Class.isA(Actor.findChar(pos), J.GnollSapper))
				and Random.Int(1 + level:distance(rockCenter, pos) // 2) == 0
			then
				rockCells:add(pos)
			end
			pos += 1
		end
	end

	--don't want to overly punish players with slow move or attack speed
	local TICK = Actor.TICK
	local delay = J.GameMath.gate(TICK, Jm.toInt(math.ceil(target:cooldown())), f32(3 * TICK))
	for _, i in rockCells do
		J.GameScene.targetedCell(i, delay)
	end

	J.Buff.append(source, GnollGeomancer.GnollRockFall, delay):setRockPositions(rockCells)

	source.sprite:attack(target.pos, function()
		--do nothing
		source.sprite:idle()
	end)

	return true
end

-- ---------- GnollGeomancer.GnollRockFall (public static, a DelayedRockFall) ----------

local GnollRockFall = Class.new(PREFIX .. "GnollRockFall", J.DelayedRockFall)
GnollGeomancer.GnollRockFall = GnollRockFall

function GnollRockFall:affectChar(ch: any)
	local Dungeon = J.Dungeon
	ch:damage(J.Random.NormalIntRange(6, 12), self)
	if ch == Dungeon.hero then
		J.Statistics.questScores[2] -= 100
	end
	if ch:isAlive() then
		J.Buff.prolong(ch, J.Paralysis, if Class.isA(ch, J.GnollGuard) then 10 else 3)
	elseif ch == Dungeon.hero then
		Dungeon.fail(self.target)
		J.GLog.n(J.Messages.get(GnollGeomancer, "rockfall_kill"))
	end
end

function GnollRockFall:affectCell(cell: number)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	if
		Dungeon.level.map[cell] ~= Terrain.EMPTY_SP
		and not Dungeon.level:adjacent(cell, Dungeon.level:entrance())
		and J.Random.Int(3) == 0
	then
		J.Level.set(cell, Terrain.MINE_BOULDER)
		J.GameScene.updateMap(cell)
	end
end

-- ---------- GnollGeomancer.RockArmor (public static, a ShieldBuff) ----------

local RockArmor = Class.new(PREFIX .. "RockArmor", J.ShieldBuff)
GnollGeomancer.RockArmor = RockArmor

GnollGeomancer.HITS = "hits"

local ABILITY_COOLDOWN = "ability_cooldown"
local LAST_ABILITY_WAS_ROCKFALL = "last_ability_was_rockfall"

local ROCK_FROM_POS = "rock_from_pos"
local ROCK_TO_POS = "rock_to_pos"

local SAPPER_ID = "sapper_id"
local SAPPER_SPAWNS = "sapper_spawns"

function GnollGeomancer:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(GnollGeomancer.HITS, self.hits)

	bundle:put(ABILITY_COOLDOWN, self.abilityCooldown)
	bundle:put(LAST_ABILITY_WAS_ROCKFALL, self.lastAbilityWasRockfall)

	if self.throwingRocksFromPos ~= nil then
		bundle:put(ROCK_FROM_POS, self.throwingRocksFromPos)
	end
	bundle:put(ROCK_TO_POS, self.throwingRockToPos)

	bundle:put(SAPPER_ID, self.sapperID)
	if self.sapperSpawns ~= nil then
		bundle:put(SAPPER_SPAWNS, self.sapperSpawns)
	end
end

function GnollGeomancer:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.hits = bundle:getInt(GnollGeomancer.HITS)
	self.abilityCooldown = bundle:getInt(ABILITY_COOLDOWN)
	self.lastAbilityWasRockfall = bundle:getBoolean(LAST_ABILITY_WAS_ROCKFALL)

	if bundle:contains(ROCK_FROM_POS) then
		self.throwingRocksFromPos = bundle:getIntArray(ROCK_FROM_POS)
	end
	self.throwingRockToPos = bundle:getInt(ROCK_TO_POS)

	self.sapperID = bundle:getInt(SAPPER_ID)
	if bundle:contains(SAPPER_SPAWNS) then
		self.sapperSpawns = bundle:getIntArray(SAPPER_SPAWNS)
	end

	if self.hits >= 3 then
		J.BossHealthBar.assignBoss(self)
	end
end

return GnollGeomancer
