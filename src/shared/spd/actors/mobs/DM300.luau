-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DM300.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested FallingRockBuff (DM300.FallingRockBuff, a DelayedRockFall).
-- The anonymous Actor of ventGas is an Actor with its act assigned on the instance (docs/PORTING.md
-- section 3); its `pos` is DM300's, as Java's Actor has no pos of its own. Checked against the
-- compiled original by tests/spec/caves_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local DelayedRockFall = J.DelayedRockFall
local DM300 = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM300", Mob)

local NONE = 0
local GAS = 1
local ROCKS = 2

function DM300:init()
	Mob.init(self)
	local Dungeon, Challenges = J.Dungeon, J.Challenges
	local Property = J.Char.Property
	self.spriteClass = J.DM300Sprite

	self.HT = if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then 400 else 300
	self.HP = self.HT
	self.EXP = 30
	self._defenseSkill = 15

	self._properties:add(Property.BOSS)
	self._properties:add(Property.INORGANIC)
	self._properties:add(Property.LARGE)

	self.pylonsActivated = 0
	self.supercharged = false
	self.chargeAnnounced = false

	self.MIN_COOLDOWN = 5
	self.MAX_COOLDOWN = if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then 7 else 9

	self.turnsSinceLastAbility = -1
	self.abilityCooldown = J.Random.NormalIntRange(self.MIN_COOLDOWN, self.MAX_COOLDOWN)

	self.lastAbility = 0

	self.invulnWarned = false

	self.immunities:add(J.Sleep)

	self.resistances:add(J.Terror)
	self.resistances:add(J.Charm)
	self.resistances:add(J.Vertigo)
	self.resistances:add(J.Cripple)
	self.resistances:add(J.Chill)
	self.resistances:add(J.Frost)
	self.resistances:add(J.Roots)
	self.resistances:add(J.Slow)
end

function DM300:damageRoll(): number
	return J.Random.NormalIntRange(15, 25)
end

function DM300:attackSkill(_target: any): number
	return 20
end

function DM300:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 10)
end

local PYLONS_ACTIVATED = "pylons_activated"
local SUPERCHARGED = "supercharged"
local CHARGE_ANNOUNCED = "charge_announced"

local TURNS_SINCE_LAST_ABILITY = "turns_since_last_ability"
local ABILITY_COOLDOWN = "ability_cooldown"

local LAST_ABILITY = "last_ability"

function DM300:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(PYLONS_ACTIVATED, self.pylonsActivated)
	bundle:put(SUPERCHARGED, self.supercharged)
	bundle:put(CHARGE_ANNOUNCED, self.chargeAnnounced)
	bundle:put(TURNS_SINCE_LAST_ABILITY, self.turnsSinceLastAbility)
	bundle:put(ABILITY_COOLDOWN, self.abilityCooldown)
	bundle:put(LAST_ABILITY, self.lastAbility)
end

function DM300:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.pylonsActivated = bundle:getInt(PYLONS_ACTIVATED)
	self.supercharged = bundle:getBoolean(SUPERCHARGED)
	self.chargeAnnounced = bundle:getBoolean(CHARGE_ANNOUNCED)
	self.turnsSinceLastAbility = bundle:getInt(TURNS_SINCE_LAST_ABILITY)
	self.abilityCooldown = bundle:getInt(ABILITY_COOLDOWN)
	self.lastAbility = bundle:getInt(LAST_ABILITY)

	if self.turnsSinceLastAbility ~= -1 then
		local BossHealthBar = J.BossHealthBar
		BossHealthBar.assignBoss(self)
		if not self.supercharged and self.pylonsActivated == self:totalPylonsToActivate() then
			BossHealthBar.bleed(true)
		end
	end
end

-- the sprite's zap or slam, or the ability at once when nobody sees it (act's four copies)
local function useGas(self: any, enemy: any): boolean
	if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
		self.sprite:zap(enemy.pos)
		return false
	else
		self:ventGas(enemy)
		J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)
		return true
	end
end

local function useRocks(self: any, enemy: any): boolean
	if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
		self.sprite:slam(enemy.pos)
		return false
	else
		self:dropRocks(enemy)
		J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)
		return true
	end
end

function DM300:act(): boolean
	local Dungeon, Random, Ballistica = J.Dungeon, J.Random, J.Ballistica
	local Char = J.Char
	local Property = Char.Property

	if self.paralysed > 0 then
		return Mob.act(self)
	end

	--ability logic only triggers if DM is not supercharged
	if not self.supercharged then
		if self.turnsSinceLastAbility >= 0 then
			self.turnsSinceLastAbility += 1
		end

		--in case DM-300 hasn't been able to act yet
		if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
			self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
			Dungeon.level:updateFieldOfView(self, self.fieldOfView)
		end

		--determine if DM can reach its enemy
		local canReach
		if self.enemy == nil or not self.enemy:isAlive() then
			if Dungeon.level:adjacent(self.pos, Dungeon.hero.pos) then
				canReach = true
			else
				canReach = (
					Dungeon.findStep(self, Dungeon.hero.pos, Dungeon.level.openSpace, self.fieldOfView, true) ~= -1
				)
			end
		else
			if Dungeon.level:adjacent(self.pos, self.enemy.pos) then
				canReach = true
			else
				canReach = (
					Dungeon.findStep(self, self.enemy.pos, Dungeon.level.openSpace, self.fieldOfView, true) ~= -1
				)
			end
		end

		if self.state ~= self.HUNTING then
			if Dungeon.hero.invisible <= 0 and canReach then
				self:beckon(Dungeon.hero.pos)
			end
		else
			if (self.enemy == nil or not self.enemy:isAlive()) and Dungeon.hero.invisible <= 0 then
				self.enemy = Dungeon.hero
			end

			local enemy = self.enemy
			--more aggressive ability usage when DM can't reach its target
			if enemy ~= nil and enemy:isAlive() and not canReach then
				--try to fire gas at an enemy we can't reach
				if self.turnsSinceLastAbility >= self.MIN_COOLDOWN then
					--use a coneAOE to try and account for trickshotting angles
					local aim = Class.make(
						J.ConeAOE,
						Class.make(Ballistica, self.pos, enemy.pos, Ballistica.WONT_STOP),
						math.huge,
						30,
						Ballistica.STOP_SOLID
					)
					if aim.cells:contains(enemy.pos) and not Char.hasProp(enemy, Property.INORGANIC) then
						self.lastAbility = GAS
						self.turnsSinceLastAbility = 0

						return useGas(self, enemy)
					--if we can't gas, or if target is inorganic then drop rocks
					--unless enemy is already stunned, we don't want to stunlock them
					elseif enemy.paralysed <= 0 then
						self.lastAbility = ROCKS
						self.turnsSinceLastAbility = 0
						return useRocks(self, enemy)
					end
				end
			elseif enemy ~= nil and enemy:isAlive() and self.fieldOfView[enemy.pos] then
				if self.turnsSinceLastAbility > self.abilityCooldown then
					if self.lastAbility == NONE then
						--50/50 either ability
						self.lastAbility = if Random.Int(2) == 0 then GAS else ROCKS
					elseif self.lastAbility == GAS then
						--more likely to use rocks
						self.lastAbility = if Random.Int(4) == 0 then GAS else ROCKS
					else
						--more likely to use gas
						self.lastAbility = if Random.Int(4) ~= 0 then GAS else ROCKS
					end

					if Char.hasProp(enemy, Property.INORGANIC) then
						self.lastAbility = ROCKS
					end

					--doesn't spend a turn if enemy is at a distance
					if Dungeon.level:adjacent(self.pos, enemy.pos) then
						self:spend(J.Actor.TICK)
					end

					self.turnsSinceLastAbility = 0
					self.abilityCooldown = Random.NormalIntRange(self.MIN_COOLDOWN, self.MAX_COOLDOWN)

					if self.lastAbility == GAS then
						return useGas(self, enemy)
					else
						return useRocks(self, enemy)
					end
				end
			end
		end
	else
		if not self.chargeAnnounced then
			self:yell(J.Messages.get(self, "supercharged"))
			self.chargeAnnounced = true
		end

		if Dungeon.hero.invisible <= 0 then
			self:beckon(Dungeon.hero.pos)
			self.state = self.HUNTING
			self.enemy = Dungeon.hero
		end
	end

	return Mob.act(self)
end

function DM300:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if enemy == J.Dungeon.hero and self.supercharged then
		J.Statistics.qualifiedForBossChallengeBadge = false
	end
	return Mob.attack(self, enemy, dmgMulti, dmgBonus, accMulti)
end

function DM300:chooseEnemy(): any
	local enemy = Mob.chooseEnemy(self)
	if self.supercharged and enemy == nil then
		enemy = J.Dungeon.hero
	end
	return enemy
end

-- move(step), final in the original, is move(step, true) (docs/PORTING.md section 9)
function DM300:move(step: number, travelling: boolean?)
	if travelling == nil then
		self:move(step, true)
		return
	end
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	Mob.move(self, step, travelling)

	if travelling then
		J.PixelScene.shake(if self.supercharged then 3 else 1, f32(0.25))
	end

	if not self.flying and Dungeon.level.map[self.pos] == Terrain.INACTIVE_TRAP and self.state == self.HUNTING then
		--don't gain energy from cells that are energized
		local PylonEnergy = J.CavesBossLevel.PylonEnergy
		if PylonEnergy.volumeAt(self.pos, PylonEnergy) > 0 then
			return
		end

		local Barrier = J.Barrier
		if Dungeon.level.heroFOV[self.pos] then
			if self:buff(Barrier) == nil then
				J.GLog.w(J.Messages.get(self, "shield"))
			end
			J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
			self.sprite:emitter():start(J.SparkParticle.STATIC, f32(0.05), 20)
			self.sprite:showStatusWithIcon(
				J.CharSprite.POSITIVE,
				tostring(30 + (self.HT - self.HP) // 10),
				J.FloatingText.SHIELDING
			)
		end

		J.Buff.affect(self, Barrier):setShield(30 + (self.HT - self.HP) // 10)
	end
end

function DM300:speed(): number
	return f32(Mob.speed(self) * (if self.supercharged then 2 else 1))
end

function DM300:notice()
	local BossHealthBar = J.BossHealthBar
	Mob.notice(self)
	if not BossHealthBar.isAssigned() then
		BossHealthBar.assignBoss(self)
		self.turnsSinceLastAbility = 0
		self:yell(J.Messages.get(self, "notice"))
		local GhostHero = J.DriedRose.GhostHero
		for _, ch in J.Actor.chars() do
			if Class.isA(ch, GhostHero) then
				ch:sayBoss()
			end
		end
	end
end

function DM300:onZapComplete()
	self:ventGas(self.enemy)
	self:next()
end

function DM300:ventGas(target: any)
	local Dungeon, Ballistica, Actor = J.Dungeon, J.Ballistica, J.Actor
	Dungeon.hero:interrupt()

	local trajectory = Class.make(Ballistica, self.pos, target.pos, Ballistica.STOP_TARGET)

	local gasMulti = if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 2 else 1

	--we delay the gas generation to just before the target acts, to prevent cases where partial turns can result in instant gas damage
	local dm = self
	local gas = Class.make(Actor)
	gas._actPriority = Actor.VFX_PRIO --add the gas before any other actor at that time
	gas.act = function(this: any): boolean
		local GameScene, Blob, ToxicGas = J.GameScene, J.Blob, J.ToxicGas
		local gasVented = 0
		GameScene.add(Blob.seed(trajectory.collisionPos, 100 * gasMulti, ToxicGas))
		for _, i in trajectory:subPath(0, trajectory.dist) do
			GameScene.add(Blob.seed(i, 20 * gasMulti, ToxicGas))
			gasVented += 20 * gasMulti
		end
		if gasVented < 250 * gasMulti then
			local toVentAround = Jm.toInt(math.ceil(f32(((250 * gasMulti) - gasVented) / 8)))
			for _, i in J.PathFinder.NEIGHBOURS8 do
				GameScene.add(Blob.seed(dm.pos + i, toVentAround, ToxicGas))
			end
		end
		Actor.remove(this)
		return true
	end
	Actor.addDelayed(gas, target:cooldown())
end

function DM300:onSlamComplete()
	self:dropRocks(self.enemy)
	self:next()
end

function DM300:dropRocks(target: any)
	local Dungeon, Ballistica, Random, PathFinder = J.Dungeon, J.Ballistica, J.Random, J.PathFinder
	local level = Dungeon.level

	Dungeon.hero:interrupt()
	local rockCenter

	--knock back 2 tiles if adjacent
	if level:adjacent(self.pos, target.pos) then
		local oppositeAdjacent = target.pos + (target.pos - self.pos)
		local trajectory = Class.make(Ballistica, target.pos, oppositeAdjacent, Ballistica.MAGIC_BOLT)
		J.WandOfBlastWave.throwChar(target, trajectory, 2, false, false, self)
		if target == Dungeon.hero then
			Dungeon.hero:interrupt()
		end
		rockCenter = trajectory.path:get(math.min(trajectory.dist, 2))

	--knock back 1 tile if there is 1 tile of space
	elseif self.fieldOfView[target.pos] and level:distance(self.pos, target.pos) == 2 then
		local oppositeAdjacent = target.pos + (target.pos - self.pos)
		local trajectory = Class.make(Ballistica, target.pos, oppositeAdjacent, Ballistica.MAGIC_BOLT)
		J.WandOfBlastWave.throwChar(target, trajectory, 1, false, false, self)
		if target == Dungeon.hero then
			Dungeon.hero:interrupt()
		end
		rockCenter = trajectory.path:get(math.min(trajectory.dist, 1))

	--otherwise no knockback
	else
		rockCenter = target.pos
	end

	local PylonEnergy = J.CavesBossLevel.PylonEnergy
	local safeCell
	repeat
		safeCell = rockCenter + PathFinder.NEIGHBOURS8[Random.Int(8)]
	until not (
			safeCell == self.pos
			or (level.solid[safeCell] and Random.Int(2) == 0)
			or (J.Blob.volumeAt(safeCell, PylonEnergy) > 0 and Random.Int(2) == 0)
		)

	local rockCells = Class.make(J.ArrayList)

	local start = rockCenter - level:width() * 3 - 3
	local pos
	for y = 0, 6 do
		pos = start + level:width() * y
		for _ = 0, 6 do
			if not level:insideMap(pos) then
				pos += 1
				continue
			end
			--add rock cell to pos, if it is not solid, and isn't the safecell
			if not level.solid[pos] and pos ~= safeCell and Random.Int(level:distance(rockCenter, pos)) == 0 then
				rockCells:add(pos)
			end
			pos += 1
		end
	end
	local TICK = J.Actor.TICK
	local delay = J.GameMath.gate(TICK, Jm.toInt(math.ceil(target:cooldown())), 3 * TICK)
	for _, i in rockCells do
		J.GameScene.targetedCell(i, delay)
	end
	--don't want to overly punish players with slow move or attack speed
	J.Buff.append(self, DM300.FallingRockBuff, delay):setRockPositions(rockCells)
end

function DM300:damage(dmg: number, src: any)
	local Dungeon, Challenges = J.Dungeon, J.Challenges
	if not J.BossHealthBar.isAssigned() then
		self:notice()
	end

	local preHP = self.HP
	Mob.damage(self, dmg, src)
	if self:isInvulnerable(Class.of(src)) then
		return
	end

	local dmgTaken = preHP - self.HP
	if dmgTaken > 0 then
		local lock = Dungeon.hero:buff(J.LockedFloor)
		if lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
			if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
				lock:addTime(f32(dmgTaken / 2))
			else
				lock:addTime(dmgTaken)
			end
		end
	end

	local threshold
	if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
		threshold = self.HT // 4 * (3 - self.pylonsActivated)
	else
		threshold = self.HT // 3 * (2 - self.pylonsActivated)
	end

	if self.HP <= threshold and threshold > 0 then
		self.HP = threshold
		self:supercharge()
	end
end

function DM300:totalPylonsToActivate(): number
	return if J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 3 else 2
end

function DM300:isInvulnerable(effect: any): boolean
	if self.supercharged and not self.invulnWarned then
		self.invulnWarned = true
		J.GLog.w(J.Messages.get(self, "charging_hint"))
	end
	return self.supercharged or Mob.isInvulnerable(self, effect)
end

function DM300:supercharge()
	local Dungeon = J.Dungeon
	self.supercharged = true
	Dungeon.level:activatePylon()
	self.pylonsActivated += 1

	self:spend(if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 2 else 3)
	self:yell(J.Messages.get(self, "charging"))
	self.sprite:showStatus(J.CharSprite.POSITIVE, J.Messages.get(self, "invulnerable"))
	self.sprite:updateChargeState(true)
	self.sprite:charge()
	self.chargeAnnounced = false
end

function DM300:isSupercharged(): boolean
	return self.supercharged
end

function DM300:loseSupercharge()
	self.supercharged = false
	self.sprite:updateChargeState(false)

	--adjust turns since last ability to prevent DM immediately using an ability when charge ends
	self.turnsSinceLastAbility = math.min(self.turnsSinceLastAbility, self.MIN_COOLDOWN - 3)

	if self.pylonsActivated < self:totalPylonsToActivate() then
		self:yell(J.Messages.get(self, "charge_lost"))
	else
		self:yell(J.Messages.get(self, "pylons_destroyed"))
		J.BossHealthBar.bleed(true)
		J.Game.runOnRenderThread(function()
			local Music = J.Music
			Music.INSTANCE:fadeOut(f32(0.5), function()
				Music.INSTANCE:play(J.Assets.Music.CAVES_BOSS_FINALE, true)
			end)
		end)
	end
end

function DM300:isAlive(): boolean
	return Mob.isAlive(self) or self.pylonsActivated < self:totalPylonsToActivate()
end

function DM300:die(cause: any)
	local Dungeon, Random, PathFinder = J.Dungeon, J.Random, J.PathFinder
	local Statistics, Badges = J.Statistics, J.Badges
	Mob.die(self, cause)

	J.GameScene.bossSlain()
	Dungeon.level:unseal()

	--60% chance of 2 shards, 30% chance of 3, 10% chance for 4. Average of 2.5
	local shards = Random.chances(J.JArray.of(0, 0, 6, 3, 1))
	for _ = 0, shards - 1 do
		local ofs
		repeat
			ofs = PathFinder.NEIGHBOURS8[Random.Int(8)]
		until Dungeon.level.passable[self.pos + ofs]
		Dungeon.level:drop(Class.make(J.MetalShard), self.pos + ofs).sprite:drop(self.pos)
	end

	Badges.validateBossSlain()
	if Statistics.qualifiedForBossChallengeBadge then
		Badges.validateBossChallengeCompleted()
	end
	Statistics.bossScores[2] += 3000

	local beacon = Dungeon.hero.belongings:getItem(J.LloydsBeacon)
	if beacon ~= nil then
		beacon:upgrade()
	end

	self:yell(J.Messages.get(self, "defeated"))
end

function DM300:getCloser(target: number): boolean
	if Mob.getCloser(self, target) then
		return true
	else
		local Dungeon, PathFinder, Actor, Terrain = J.Dungeon, J.PathFinder, J.Actor, J.Terrain
		local level = Dungeon.level
		if
			not self.supercharged
			or self.state ~= self.HUNTING
			or self.rooted
			or target == self.pos
			or level:adjacent(self.pos, target)
		then
			return false
		end

		local bestpos = self.pos
		for _, i in PathFinder.NEIGHBOURS8 do
			if
				Actor.findChar(self.pos + i) == nil
				and level:trueDistance(bestpos, target) > level:trueDistance(self.pos + i, target)
			then
				bestpos = self.pos + i
			end
		end
		if bestpos ~= self.pos then
			J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)

			local CavesBossLevel = J.CavesBossLevel
			local gate = CavesBossLevel.gate
			local LightWall = J.WallOfLight.LightWall
			for _, i in PathFinder.NEIGHBOURS9 do
				if level.map[self.pos + i] == Terrain.WALL or level.map[self.pos + i] == Terrain.WALL_DECO then
					local p = level:cellToPoint(self.pos + i)
					if p.y < gate.bottom and p.x >= gate.left - 2 and p.x < gate.right + 2 then
						continue --don't break the gate or walls around the gate
					end
					if not CavesBossLevel.diggableArea:inside(p) then
						continue --Don't break any walls out of the boss arena
					end
					J.Level.set(self.pos + i, Terrain.EMPTY_DECO)
					J.GameScene.updateMap(self.pos + i)
				end
				if level.blobs:get(LightWall) ~= nil then
					level.blobs:get(LightWall):clear(self.pos + i)
				end
			end
			level:cleanWalls()
			Dungeon.observe()
			self:spend(if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 2 else 3)

			bestpos = self.pos
			for _, i in PathFinder.NEIGHBOURS8 do
				if
					Actor.findChar(self.pos + i) == nil
					and level.openSpace[self.pos + i]
					and level:trueDistance(bestpos, target) > level:trueDistance(self.pos + i, target)
				then
					bestpos = self.pos + i
				end
			end

			if bestpos ~= self.pos then
				self:move(bestpos)
			end
			J.PixelScene.shake(5, 1)

			return true
		end

		return false
	end
end

function DM300:description(): string
	local desc = Mob.description(self)
	if self.supercharged then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_supercharged")
	end
	return desc
end

-- ---------- DM300.FallingRockBuff (public static, a DelayedRockFall) ----------

local FallingRockBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM300$FallingRockBuff", DelayedRockFall)
DM300.FallingRockBuff = FallingRockBuff

function FallingRockBuff:affectChar(ch: any)
	local Dungeon, Random, Challenges = J.Dungeon, J.Random, J.Challenges
	if not (Class.isA(ch, DM300) or Class.isA(ch, J.Pylon)) then
		if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
			ch:damage(Random.NormalIntRange(10, 20), self)
		else
			ch:damage(Random.NormalIntRange(6, 12), self)
		end
		if ch:isAlive() then
			J.Buff.prolong(ch, J.Paralysis, if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then 5 else 3)
		elseif ch == Dungeon.hero then
			Dungeon.fail(self.target)
			J.GLog.n(J.Messages.get(J.GnollGeomancer, "rockfall_kill"))
		end
	end
end

return DM300
