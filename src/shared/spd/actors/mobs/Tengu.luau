-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Tengu.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The prison's boss, with its abilities: BombAbility (and its BombItem), FireAbility (and its
-- FireBlob), ShockerAbility (and its ShockerBlob and ShockerItem), as Tengu.BombAbility and so on.
-- The private Hunting is `Tengu.Hunting` (docs/PORTING.md section 9, Mob's states); the private
-- static throwingChar is a module local; the anonymous Actors damage() adds are Actors with their
-- act assigned. FireAbility's HashSet<Integer> keeps Java's bucket order (section 4). Checked by
-- tests/spec/prison_mobs.spec.luau and, as PrisonBossLevel stores him, by the levelgen fixtures.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Tengu = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Tengu", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Tengu$Hunting", Mob.Hunting))
Tengu.Hunting = Hunting

--so that mobs can also use this
local throwingChar: any = nil

local BOMB_ABILITY = 0
local FIRE_ABILITY = 1
local SHOCKER_ABILITY = 2

function Tengu:init()
	Mob.init(self)
	local Dungeon, Challenges = J.Dungeon, J.Challenges
	self.spriteClass = J.TenguSprite

	self.HT = if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then 250 else 200
	self.HP = self.HT
	self.EXP = 20
	self._defenseSkill = 15

	self.HUNTING = Class.make(Hunting, self)

	self._properties:add(J.Char.Property.BOSS)

	self.viewDistance = 12

	self.loading = false

	self.immunities:add(J.Roots)
	self.immunities:add(J.Blindness)
	self.immunities:add(J.Dread)
	self.immunities:add(J.Terror)

	self.lastAbility = -1
	self.abilitiesUsed = 0
	self.arenaJumps = 0

	--starts at 2, so one turn and then first ability
	self.abilityCooldown = 2
end

function Tengu:damageRoll(): number
	return J.Random.NormalIntRange(6, 12)
end

function Tengu:attackSkill(target: any): number
	if J.Dungeon.level:adjacent(self.pos, target.pos) then
		return 10
	else
		return 20
	end
end

function Tengu:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 5)
end

--Tengu is immune to debuffs and damage when removed from the level
function Tengu:add(buff: any): boolean
	if J.Actor.chars():contains(self) or Class.isA(buff, J.Doom) or self.loading then
		return Mob.add(self, buff)
	end
	return false
end

-- an Actor of VFX priority that removes itself and runs `fn` (the anonymous Actors of damage())
local function vfxActor(fn: () -> ()): any
	local Actor = J.Actor
	local a = Class.make(Actor)
	a._actPriority = Actor.VFX_PRIO
	a.act = function(this: any): boolean
		Actor.remove(this)
		fn()
		return true
	end
	return a
end

function Tengu:damage(dmg: number, src: any)
	local Dungeon, Challenges, Actor = J.Dungeon, J.Challenges, J.Actor
	if not Dungeon.level.mobs:contains(self) then
		return
	end

	local State = J.PrisonBossLevel.State
	local state = Dungeon.level:state()

	local hpBracket = self.HT // 8

	local curbracket = Jm.idiv(self.HP, hpBracket)

	local beforeHitHP = self.HP
	Mob.damage(self, dmg, src)

	--cannot be hit through multiple brackets at a time
	if self.HP <= (curbracket - 1) * hpBracket then
		self.HP = (curbracket - 1) * hpBracket + 1
	end

	local newBracket = Jm.idiv(self.HP, hpBracket)
	dmg = beforeHitHP - self.HP

	local lock = Dungeon.hero:buff(J.LockedFloor)
	if lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
		if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
			lock:addTime(f32(2 * dmg / f32(3)))
		else
			lock:addTime(dmg)
		end
	end

	--phase 2 of the fight is over
	if self.HP == 0 and state == State.FIGHT_ARENA then
		--let full attack action complete first
		Actor.add(vfxActor(function()
			Dungeon.level:progress()
		end))
		return
	end

	--phase 1 of the fight is over
	if state == State.FIGHT_START and self.HP <= self.HT // 2 then
		self.HP = (self.HT // 2)
		self:yell(J.Messages.get(self, "interesting"))
		Dungeon.level:progress()
		J.BossHealthBar.bleed(true)

	--if tengu has lost a certain amount of hp, jump
	elseif newBracket ~= curbracket then
		--let full attack action complete first
		Actor.add(vfxActor(function()
			self:jump()
		end))
		return
	end
end

function Tengu:isAlive(): boolean
	--Tengu has special death rules, see prisonbosslevel.progress()
	return Mob.isAlive(self) or J.Dungeon.level.mobs:contains(self)
end

function Tengu:die(cause: any)
	local Dungeon, Statistics, Badges = J.Dungeon, J.Statistics, J.Badges
	if Dungeon.hero.subClass == J.HeroSubClass.NONE then
		Dungeon.level:drop(Class.make(J.TengusMask), self.pos).sprite:drop()
	end

	J.GameScene.bossSlain()
	Mob.die(self, cause)

	Badges.validateBossSlain()
	if Statistics.qualifiedForBossChallengeBadge then
		Badges.validateBossChallengeCompleted()
	end
	Statistics.bossScores[1] += 2000

	local beacon = Dungeon.hero.belongings:getItem(J.LloydsBeacon)
	if beacon ~= nil then
		beacon:upgrade()
	end

	self:yell(J.Messages.get(self, "defeated"))
end

function Tengu:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Class.make(Ballistica, self.pos, enemy.pos, Ballistica.PROJECTILE).collisionPos == enemy.pos
end

-- Speck.WOOL burst at a cell, as jump() shows one
local function puff(cell: number)
	local Speck = J.Speck
	J.CellEmitter.get(cell):burst(Speck.factory(Speck.WOOL), 6)
end

function Tengu:jump()
	local Dungeon, Actor, Random = J.Dungeon, J.Actor, J.Random
	local Sample, Assets = J.Sample, J.Assets

	--in case tengu hasn't had a chance to act yet
	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = JArray.new(Dungeon.level:length(), false)
		Dungeon.level:updateFieldOfView(self, self.fieldOfView)
	end

	if self.enemy == nil then
		self.enemy = self:chooseEnemy()
	end
	if self.enemy == nil then
		self.enemy = Dungeon.hero --jump away from hero if nothing else is being targeted
	end
	local enemy = self.enemy

	local newPos
	if Class.isA(Dungeon.level, J.PrisonBossLevel) then
		local level = Dungeon.level

		--if we're in phase 1, want to warp around within the room
		if level:state() == J.PrisonBossLevel.State.FIGHT_START then
			level:cleanTenguCell()

			local tries = 100
			repeat
				newPos = Dungeon.level:randomTenguCellPos()
				tries -= 1
			until not (
					tries > 0
					and (
						level:trueDistance(newPos, enemy.pos) <= f32(3.5)
						or level:trueDistance(newPos, Dungeon.hero.pos) <= f32(3.5)
						or Actor.findChar(newPos) ~= nil
					)
				)

			if tries <= 0 then
				newPos = self.pos
			end

			if level.heroFOV[self.pos] then
				puff(self.pos)
			end

			self.sprite:move(self.pos, newPos)
			self:move(newPos)

			if level.heroFOV[newPos] then
				puff(newPos)
			end
			Sample.INSTANCE:play(Assets.Sounds.PUFF)

			local fill =
				f32(f32(0.9) - f32(f32(0.5) * f32(f32(self.HP - f32(self.HT / f32(2))) / f32(self.HT / f32(2)))))
			level:placeTrapsInTenguCell(fill)

		--otherwise, jump in a larger possible area, as the room is bigger
		else
			local tries = 100
			repeat
				newPos = Random.Int(level:length())
				tries -= 1
			until not (
					tries > 0
					and (
						level.solid[newPos]
						or level:distance(newPos, enemy.pos) < 5
						or level:distance(newPos, enemy.pos) > 7
						or level:distance(newPos, Dungeon.hero.pos) < 5
						or level:distance(newPos, Dungeon.hero.pos) > 7
						or level:distance(newPos, self.pos) < 5
						or Actor.findChar(newPos) ~= nil
						or Dungeon.level.heaps:get(newPos) ~= nil
					)
				)

			if tries <= 0 then
				newPos = self.pos
			end

			if level.heroFOV[self.pos] then
				puff(self.pos)
			end

			self.sprite:move(self.pos, newPos)
			self:move(newPos)

			if self.arenaJumps < 4 then
				self.arenaJumps += 1
			end

			if level.heroFOV[newPos] then
				puff(newPos)
			end
			Sample.INSTANCE:play(Assets.Sounds.PUFF)
		end

	--if we're on another type of level
	else
		local level = Dungeon.level

		newPos = level:randomRespawnCell(self)

		if level.heroFOV[self.pos] then
			puff(self.pos)
		end

		self.sprite:move(self.pos, newPos)
		self:move(newPos)

		if level.heroFOV[newPos] then
			puff(newPos)
		end
		Sample.INSTANCE:play(Assets.Sounds.PUFF)
	end
end

function Tengu:notice()
	Mob.notice(self)
	local BossHealthBar, Dungeon = J.BossHealthBar, J.Dungeon
	if not BossHealthBar.isAssigned() then
		BossHealthBar.assignBoss(self)
		if self.HP <= self.HT // 2 then
			BossHealthBar.bleed(true)
		end
		if self.HP == self.HT then
			self:yell(J.Messages.get(self, "notice_gotcha", Dungeon.hero:name()))
			local GhostHero = J.DriedRose.GhostHero
			for _, ch in J.Actor.chars() do
				if Class.isA(ch, GhostHero) then
					ch:sayBoss()
				end
			end
		else
			self:yell(J.Messages.get(self, "notice_have", Dungeon.hero:name()))
		end
	end
end

local LAST_ABILITY = "last_ability"
local ABILITIES_USED = "abilities_used"
local ARENA_JUMPS = "arena_jumps"
local ABILITY_COOLDOWN = "ability_cooldown"

function Tengu:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(LAST_ABILITY, self.lastAbility)
	bundle:put(ABILITIES_USED, self.abilitiesUsed)
	bundle:put(ARENA_JUMPS, self.arenaJumps)
	bundle:put(ABILITY_COOLDOWN, self.abilityCooldown)
end

function Tengu:restoreFromBundle(bundle: any)
	self.loading = true
	Mob.restoreFromBundle(self, bundle)
	self.loading = false
	self.lastAbility = bundle:getInt(LAST_ABILITY)
	self.abilitiesUsed = bundle:getInt(ABILITIES_USED)
	self.arenaJumps = bundle:getInt(ARENA_JUMPS)
	self.abilityCooldown = bundle:getInt(ABILITY_COOLDOWN)

	local BossHealthBar = J.BossHealthBar
	BossHealthBar.assignBoss(self)
	if self.HP <= self.HT // 2 then
		BossHealthBar.bleed(true)
	end
end

-- ---------- Tengu.Hunting (private) ----------
--tengu is always hunting, and can use simpler rules because he never moves

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	mob.enemySeen = enemyInFOV
	if enemyInFOV and not mob:isCharmedBy(mob.enemy) and mob:canAttack(mob.enemy) then
		if mob:canUseAbility() then
			return mob:useAbility()
		end

		mob.recentlyAttackedBy:clear()
		mob.target = mob.enemy.pos
		return mob:doAttack(mob.enemy)
	else
		return self:handleUnreachableTarget(enemyInFOV, justAlerted)
	end
end

function Hunting:handleUnreachableTarget(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local oldEnemy = mob.enemy
	mob.enemy = nil
	mob.enemy = mob:chooseEnemy()
	if mob.enemy ~= nil and mob.enemy ~= oldEnemy then
		self.recursing = true
		local result = self:act(enemyInFOV, justAlerted)
		self.recursing = false
		return result
	end

	--attempt to use an ability, even if enemy can't be decided
	--Tengu is always hunting, so we don't lose enemy in this case
	if mob:canUseAbility() then
		return mob:useAbility()
	end

	mob:spend(J.Actor.TICK)
	return true
end

--*****************************************************************************************
--***** Tengu abilities. These are expressed in game logic as buffs, blobs, and items *****
--*****************************************************************************************

--expects to be called once per turn;
function Tengu:canUseAbility(): boolean
	local Dungeon, Challenges = J.Dungeon, J.Challenges
	if self.HP > self.HT // 2 then
		return false
	end

	if self.abilitiesUsed >= self:targetAbilityUses() then
		return false
	else
		self.abilityCooldown -= 1

		if
			self:targetAbilityUses() - self.abilitiesUsed >= 4
			and not Dungeon.isChallenged(Challenges.STRONGER_BOSSES)
		then
			--Very behind in ability uses, use one right away!
			--but not on bosses challenge, we already cast quickly then
			self.abilityCooldown = 0
		elseif self:targetAbilityUses() - self.abilitiesUsed >= 3 then
			--moderately behind in uses, use one every other action.
			if self.abilityCooldown == -1 or self.abilityCooldown > 1 then
				self.abilityCooldown = 1
			end
		else
			--standard delay before ability use, 1-4 turns
			if self.abilityCooldown == -1 then
				self.abilityCooldown = J.Random.IntRange(1, 4)
			end
		end

		if self.abilityCooldown == 0 then
			return true
		else
			return false
		end
	end
end

function Tengu:targetAbilityUses(): number
	--1 base ability use, plus 2 uses per jump
	local targetAbilityUses = 1 + 2 * self.arenaJumps

	--and ane extra 2 use for jumps 3 and 4
	targetAbilityUses += math.max(0, self.arenaJumps - 2)

	return targetAbilityUses
end

function Tengu:useAbility(): boolean
	local Dungeon, Challenges, Random, Actor = J.Dungeon, J.Challenges, J.Random, J.Actor
	local abilityUsed = false
	local abilityToUse = -1

	while not abilityUsed do
		if self.abilitiesUsed == 0 then
			abilityToUse = BOMB_ABILITY
		elseif self.abilitiesUsed == 1 then
			abilityToUse = SHOCKER_ABILITY
		elseif Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
			abilityToUse = Random.Int(2) * 2 --0 or 2, can't roll fire ability with challenge
		else
			abilityToUse = Random.Int(3)
		end

		--all abilities always target the hero, even if something else is taking Tengu's normal attacks

		--If we roll the same ability as last time, 9/10 chance to reroll
		if abilityToUse ~= self.lastAbility or Random.Int(10) == 0 then
			if abilityToUse == FIRE_ABILITY then
				abilityUsed = Tengu.throwFire(self, Dungeon.hero)
			elseif abilityToUse == SHOCKER_ABILITY then
				abilityUsed = Tengu.throwShocker(self, Dungeon.hero)
				--if Tengu cannot use his shocker ability second, use fire instead.
				if self.abilitiesUsed == 1 and not abilityUsed then
					abilityToUse = FIRE_ABILITY
					abilityUsed = Tengu.throwFire(self, Dungeon.hero)
				end
			else
				abilityUsed = Tengu.throwBomb(self, Dungeon.hero)
				--if Tengu cannot use his bomb ability first, use fire instead.
				if self.abilitiesUsed == 0 and not abilityUsed then
					abilityToUse = FIRE_ABILITY
					abilityUsed = Tengu.throwFire(self, Dungeon.hero)
				end
			end
			--always use the fire ability with the bosses challenge
			if abilityUsed and abilityToUse ~= FIRE_ABILITY and Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
				Tengu.throwFire(self, Dungeon.hero)
			end
		end
	end

	--spend 1 less turn if seriously behind on ability uses
	if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
		-- selene: allow(empty_if)
		if self:targetAbilityUses() - self.abilitiesUsed >= 4 then
			--spend no time
		else
			self:spend(Actor.TICK)
		end
	else
		if self:targetAbilityUses() - self.abilitiesUsed >= 4 then
			self:spend(Actor.TICK)
		else
			self:spend(2 * Actor.TICK)
		end
	end

	self.lastAbility = abilityToUse
	self.abilitiesUsed += 1
	return self.lastAbility == FIRE_ABILITY
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Tengu$"
local Buff = J.Buff
local Blob = J.Blob
local Item = J.Item

-- thrower throws `item` at cell; on landing it is thrown there and the thrower acts on
local function throwAt(thrower: any, finalTargetCell: number, item: any)
	thrower.sprite:zap(finalTargetCell)
	thrower.sprite.parent:recycle(J.MissileSprite):reset(thrower.sprite, finalTargetCell, item, function()
		item:onThrow(finalTargetCell)
		thrower:next()
	end)
end

--******************
--***Bomb Ability***
--******************

--returns true if bomb was thrown
function Tengu.throwBomb(thrower: any, target: any): boolean
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local targetCell = -1

	--Targets closest cell which is adjacent to target and has no existing bombs
	for _, i in J.PathFinder.NEIGHBOURS8 do
		local cell = target.pos + i
		local bombHere = false
		for _, b in thrower:buffs(Tengu.BombAbility) do
			if b.bombPos == cell then
				bombHere = true
			end
		end
		if
			not bombHere
			and not level.solid[cell]
			and (
				targetCell == -1
				or level:trueDistance(cell, thrower.pos) < level:trueDistance(targetCell, thrower.pos)
			)
		then
			targetCell = cell
		end
	end

	if targetCell == -1 then
		return false
	end

	throwingChar = thrower
	throwAt(thrower, targetCell, Class.make(Tengu.BombAbility.BombItem))
	return true
end

-- ---------- Tengu.BombAbility (public static) ----------

local BombAbility = Class.new(PREFIX .. "BombAbility", Buff)
Tengu.BombAbility = BombAbility

function BombAbility:init()
	Buff.init(self)
	self.bombPos = -1
	self.timer = 3

	self.smokeEmitters = Class.make(J.ArrayList)
end

function BombAbility:act(): boolean
	local Dungeon, Actor, PathFinder = J.Dungeon, J.Actor, J.PathFinder
	if self.smokeEmitters:isEmpty() then
		self:fx(true)
	end

	local p = J.DungeonTilemap.raisedTileCenterToWorld(self.bombPos)
	local FloatingText, WARNING = J.FloatingText, J.CharSprite.WARNING
	if self.timer == 3 then
		FloatingText.show(p.x, p.y, self.bombPos, "3...", WARNING)
	elseif self.timer == 2 then
		FloatingText.show(p.x, p.y, self.bombPos, "2...", WARNING)
	elseif self.timer == 1 then
		FloatingText.show(p.x, p.y, self.bombPos, "1...", WARNING)
	else
		PathFinder.buildDistanceMap(self.bombPos, J.BArray.not_(Dungeon.level.solid, nil), 2)
		for cell = 0, PathFinder.distance.length - 1 do
			if PathFinder.distance[cell] < Jm.INT_MAX then
				local ch = Actor.findChar(cell)
				if ch ~= nil and not Class.isA(ch, Tengu) then
					local dmg = J.Random.NormalIntRange(5 + Dungeon.scalingDepth(), 10 + Dungeon.scalingDepth() * 2)
					dmg -= ch:drRoll()

					if dmg > 0 then
						ch:damage(dmg, J.Bomb)
					end

					if ch == Dungeon.hero then
						local Statistics = J.Statistics
						Statistics.qualifiedForBossChallengeBadge = false
						Statistics.bossScores[1] -= 100

						if not ch:isAlive() then
							Dungeon.fail(Tengu)
						end
					end
				end
			end
		end

		local h = Dungeon.level.heaps:get(self.bombPos)
		if h ~= nil then
			for _, i in h.items:toArray() do
				if Class.isA(i, BombAbility.BombItem) then
					h:remove(i)
				end
			end
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
		self:detach()
		return true
	end

	self.timer -= 1
	self:spend(Actor.TICK)
	return true
end

function BombAbility:fx(on: boolean)
	local PathFinder = J.PathFinder
	if on and self.bombPos ~= -1 then
		PathFinder.buildDistanceMap(self.bombPos, J.BArray.not_(J.Dungeon.level.solid, nil), 2)
		for i = 0, PathFinder.distance.length - 1 do
			if PathFinder.distance[i] < Jm.INT_MAX then
				local e = J.CellEmitter.get(i)
				e:pour(J.SmokeParticle.FACTORY, f32(0.25))
				self.smokeEmitters:add(e)
			end
		end
	elseif not on then
		for _, e in self.smokeEmitters do
			e:burst(J.BlastParticle.FACTORY, 2)
		end
	end
end

local BOMB_POS = "bomb_pos"
local TIMER = "timer"

function BombAbility:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BOMB_POS, self.bombPos)
	bundle:put(TIMER, self.timer)
end

function BombAbility:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.bombPos = bundle:getInt(BOMB_POS)
	self.timer = bundle:getInt(TIMER)
end

-- ---------- Tengu.BombAbility.BombItem (public static) ----------

local BombItem = Class.new(PREFIX .. "BombAbility$BombItem", Item)
BombAbility.BombItem = BombItem

function BombItem:init()
	Item.init(self)
	self.dropsDownHeap = true
	self.unique = true

	self._image = J.ItemSpriteSheet.TENGU_BOMB
end

function BombItem:doPickUp(_hero: any, _pos: number?): boolean
	J.GLog.w(J.Messages.get(self, "cant_pickup"))
	return false
end

function BombItem:onThrow(cell: number)
	Item.onThrow(self, cell)
	if throwingChar ~= nil then
		Buff.append(throwingChar, BombAbility).bombPos = cell
		throwingChar = nil
	else
		Buff.append(Item.curUser, BombAbility).bombPos = cell
	end
end

function BombItem:emitter(): any
	local emitter = Class.make(J.Emitter)
	emitter:pos(f32(7.5), f32(3.5))
	emitter.fillTarget = false
	emitter:pour(J.SmokeParticle.SPEW, f32(0.05))
	return emitter
end

--******************
--***Fire Ability***
--******************

function Tengu.throwFire(thrower: any, target: any): boolean
	local Ballistica, PathFinder, Speck = J.Ballistica, J.PathFinder, J.Speck
	local aim = Class.make(Ballistica, thrower.pos, target.pos, Ballistica.WONT_STOP)

	local CIRCLE8 = PathFinder.CIRCLE8
	for i = 0, CIRCLE8.length - 1 do
		if aim.sourcePos + CIRCLE8[i] == aim.path:get(1) then
			thrower.sprite:zap(target.pos)
			Buff.append(thrower, Tengu.FireAbility).direction = i

			thrower.sprite:emitter():start(Speck.factory(Speck.STEAM), f32(0.03), 10)
			return true
		end
	end

	return false
end

-- ---------- Tengu.FireAbility (public static) ----------

local FireAbility = Class.new(PREFIX .. "FireAbility", Buff)
Tengu.FireAbility = FireAbility

function FireAbility:init()
	Buff.init(self)
	self.direction = 0
	self.curCells = nil :: any

	self.toCells = Class.make(J.HashSet)
end

function FireAbility:act(): boolean
	local FireBlob = FireAbility.FireBlob
	self.toCells:clear()

	if self.curCells == nil then
		self.curCells = JArray.new(1, 0)
		self.curCells[0] = self.target.pos
		self:spreadFromCell(self.curCells[0])
	else
		for _, c in self.curCells do
			if Blob.volumeAt(c, FireBlob) > 0 then
				self:spreadFromCell(c)
			end
		end
	end

	for _, c in self.curCells do
		self.toCells:remove(c)
	end

	if self.toCells:isEmpty() then
		self:detach()
	else
		self.curCells = JArray.new(self.toCells:size(), 0)
		local i = 0
		for _, c in self.toCells do
			J.GameScene.add(Blob.seed(c, 2, FireBlob))
			self.curCells[i] = c
			i += 1
		end
	end

	self:spend(J.Actor.TICK)
	return true
end

function FireAbility:spreadFromCell(cell: number)
	local solid = J.Dungeon.level.solid
	local CIRCLE8 = J.PathFinder.CIRCLE8
	local direction = self.direction
	if not solid[cell + CIRCLE8[self:left(direction)]] then
		self.toCells:add(cell + CIRCLE8[self:left(direction)])
	end
	if not solid[cell + CIRCLE8[direction]] then
		self.toCells:add(cell + CIRCLE8[direction])
	end
	if not solid[cell + CIRCLE8[self:right(direction)]] then
		self.toCells:add(cell + CIRCLE8[self:right(direction)])
	end
end

function FireAbility:left(direction: number): number
	return if direction == 0 then 7 else direction - 1
end

function FireAbility:right(direction: number): number
	return if direction == 7 then 0 else direction + 1
end

local DIRECTION = "direction"
local CUR_CELLS = "cur_cells"

function FireAbility:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(DIRECTION, self.direction)
	if self.curCells ~= nil then
		bundle:put(CUR_CELLS, self.curCells)
	end
end

function FireAbility:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.direction = bundle:getInt(DIRECTION)
	if bundle:contains(CUR_CELLS) then
		self.curCells = bundle:getIntArray(CUR_CELLS)
	end
end

-- ---------- Tengu.FireAbility.FireBlob (public static) ----------

local FireBlob = Class.new(PREFIX .. "FireAbility$FireBlob", Blob)
FireAbility.FireBlob = FireBlob

function FireBlob:init()
	Blob.init(self)
	self._actPriority = J.Actor.BUFF_PRIO - 1
	self.alwaysVisible = true
end

function FireBlob:evolve()
	local Dungeon, Actor, Statistics = J.Dungeon, J.Actor, J.Statistics
	local level = Dungeon.level
	local observe = false
	local burned = false

	local area, cur, off = self.area, self.cur, self.off
	local cell
	for i = area.left, area.right - 1 do
		for j = area.top, area.bottom - 1 do
			cell = i + j * Dungeon.level:width()
			off[cell] = Jm.toInt(J.GameMath.gate(0, cur[cell] - 1, 1))

			if off[cell] > 0 then
				self.volume += off[cell]
			end

			if cur[cell] > 0 and off[cell] == 0 then
				--similar to fire.burn(), but Tengu is immune, and hero loses score
				local ch = Actor.findChar(cell)
				if ch ~= nil and not ch:isImmune(J.Fire) and not Class.isA(ch, Tengu) then
					Buff.affect(ch, J.Burning):reignite(ch)
				end
				if ch == Dungeon.hero then
					Statistics.qualifiedForBossChallengeBadge = false
					Statistics.bossScores[1] -= 100
				end

				local heap = level.heaps:get(cell)
				if heap ~= nil then
					heap:burn()
				end

				local plant = level.plants:get(cell)
				if plant ~= nil then
					plant:wither()
				end

				if level.flamable[cell] then
					level:destroy(cell)

					observe = true
					J.GameScene.updateMap(cell)
				end

				burned = true
				J.CellEmitter.get(cell):start(J.FlameParticle.FACTORY, f32(0.03), 10)
			end
		end
	end

	if observe then
		Dungeon.observe()
	end

	if burned then
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	end
end

function FireBlob:use(emitter: any)
	Blob.use(self, emitter)

	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.STEAM), f32(0.2))
end

function FireBlob:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

--*********************
--***Shocker Ability***
--*********************

--returns true if shocker was thrown
function Tengu.throwShocker(thrower: any, target: any): boolean
	local level = J.Dungeon.level
	local targetCell = -1

	--Targets closest cell which is adjacent to target, and not adjacent to thrower or another shocker
	for _, i in J.PathFinder.NEIGHBOURS8 do
		local cell = target.pos + i
		if level:distance(cell, thrower.pos) >= 2 and not level.solid[cell] then
			local validTarget = true
			for _, s in thrower:buffs(Tengu.ShockerAbility) do
				if level:distance(cell, s.shockerPos) < 2 then
					validTarget = false
					break
				end
			end
			if validTarget and level:trueDistance(cell, thrower.pos) < level:trueDistance(targetCell, thrower.pos) then
				targetCell = cell
			end
		end
	end

	if targetCell == -1 then
		return false
	end

	throwingChar = thrower
	throwAt(thrower, targetCell, Class.make(Tengu.ShockerAbility.ShockerItem))
	return true
end

-- ---------- Tengu.ShockerAbility (public static) ----------

local ShockerAbility = Class.new(PREFIX .. "ShockerAbility", Buff)
Tengu.ShockerAbility = ShockerAbility

function ShockerAbility:init()
	Buff.init(self)
	self.shockerPos = 0
	-- a Boolean: nil, true or false
	self.shockingOrdinals = nil :: boolean?
end

function ShockerAbility:act(): boolean
	local Dungeon, Lightning = J.Dungeon, J.Lightning
	local w = Dungeon.level:width()
	local pos = self.shockerPos
	if self.shockingOrdinals == nil then
		self.shockingOrdinals = J.Random.Int(2) == 1

		self:spreadblob()
	elseif self.shockingOrdinals then
		self.target.sprite.parent:add(Class.make(Lightning, pos - 1 - w, pos + 1 + w, nil))
		self.target.sprite.parent:add(Class.make(Lightning, pos - 1 + w, pos + 1 - w, nil))

		if Dungeon.level:distance(Dungeon.hero.pos, pos) <= 1 then
			J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
		end

		self.shockingOrdinals = false
		self:spreadblob()
	else
		self.target.sprite.parent:add(Class.make(Lightning, pos - w, pos + w, nil))
		self.target.sprite.parent:add(Class.make(Lightning, pos - 1, pos + 1, nil))

		if Dungeon.level:distance(Dungeon.hero.pos, pos) <= 1 then
			J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
		end

		self.shockingOrdinals = true
		self:spreadblob()
	end

	self:spend(J.Actor.TICK)
	return true
end

function ShockerAbility:spreadblob()
	local GameScene = J.GameScene
	local ShockerBlob = ShockerAbility.ShockerBlob
	local CIRCLE8 = J.PathFinder.CIRCLE8
	GameScene.add(Blob.seed(self.shockerPos, 1, ShockerBlob))
	for i = if self.shockingOrdinals then 0 else 1, CIRCLE8.length - 1, 2 do
		if not J.Dungeon.level.solid[self.shockerPos + CIRCLE8[i]] then
			GameScene.add(Blob.seed(self.shockerPos + CIRCLE8[i], 2, ShockerBlob))
		end
	end
end

local SHOCKER_POS = "shocker_pos"
local SHOCKING_ORDINALS = "shocking_ordinals"

function ShockerAbility:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(SHOCKER_POS, self.shockerPos)
	if self.shockingOrdinals ~= nil then
		bundle:put(SHOCKING_ORDINALS, self.shockingOrdinals)
	end
end

function ShockerAbility:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.shockerPos = bundle:getInt(SHOCKER_POS)
	if bundle:contains(SHOCKING_ORDINALS) then
		self.shockingOrdinals = bundle:getBoolean(SHOCKING_ORDINALS)
	end
end

-- ---------- Tengu.ShockerAbility.ShockerBlob (public static) ----------

local ShockerBlob = Class.new(PREFIX .. "ShockerAbility$ShockerBlob", Blob)
ShockerAbility.ShockerBlob = ShockerBlob

function ShockerBlob:init()
	Blob.init(self)
	self._actPriority = J.Actor.BUFF_PRIO - 1
	self.alwaysVisible = true
end

function ShockerBlob:evolve()
	local Dungeon, Actor, Statistics = J.Dungeon, J.Actor, J.Statistics
	local shocked = false

	local area, cur, off = self.area, self.cur, self.off
	local cell
	for i = area.left, area.right - 1 do
		for j = area.top, area.bottom - 1 do
			cell = i + j * Dungeon.level:width()
			off[cell] = if cur[cell] > 0 then cur[cell] - 1 else 0

			if off[cell] > 0 then
				self.volume += off[cell]
			end

			if cur[cell] > 0 and off[cell] == 0 then
				shocked = true

				local ch = Actor.findChar(cell)
				if ch ~= nil and not Class.isA(ch, Tengu) then
					ch:damage(2 + Dungeon.scalingDepth(), Class.make(J.Electricity))

					if ch == Dungeon.hero then
						Statistics.qualifiedForBossChallengeBadge = false
						Statistics.bossScores[1] -= 100
						if not ch:isAlive() then
							Dungeon.fail(Tengu)
							J.GLog.n(J.Messages.get(J.Electricity, "ondeath"))
						end
					end
				end
			end
		end
	end

	if shocked then
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end
end

function ShockerBlob:use(emitter: any)
	Blob.use(self, emitter)

	emitter:pour(J.SparkParticle.STATIC, f32(0.10))
end

function ShockerBlob:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

-- ---------- Tengu.ShockerAbility.ShockerItem (public static) ----------

local ShockerItem = Class.new(PREFIX .. "ShockerAbility$ShockerItem", Item)
ShockerAbility.ShockerItem = ShockerItem

function ShockerItem:init()
	Item.init(self)
	self.dropsDownHeap = true
	self.unique = true

	self._image = J.ItemSpriteSheet.TENGU_SHOCKER
end

function ShockerItem:doPickUp(_hero: any, _pos: number?): boolean
	J.GLog.w(J.Messages.get(self, "cant_pickup"))
	return false
end

function ShockerItem:onThrow(cell: number)
	Item.onThrow(self, cell)
	local buff
	if throwingChar ~= nil then
		buff = Buff.append(throwingChar, ShockerAbility)
		throwingChar = nil
	else
		buff = Buff.append(Item.curUser, ShockerAbility)
	end
	buff.shockerPos = cell
	buff:spendToWhole() --to ensure its aligned with blob logic
end

function ShockerItem:emitter(): any
	local emitter = Class.make(J.Emitter)
	emitter:pos(5, 5)
	emitter.fillTarget = false
	emitter:pour(J.SparkParticle.FACTORY, f32(0.1))
	return emitter
end

return Tengu
