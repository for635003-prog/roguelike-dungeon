-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Necromancer.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- With its nested SummoningBlockDamage, NecroSkeleton and NecroSkeleton.NecroSkeletonSprite
-- (Necromancer.NecroSkeleton.NecroSkeletonSprite); the private Hunting is `Necromancer.Hunting`
-- (docs/PORTING.md section 9, Mob's states). The private fields mySkeleton and storedSkeletonID
-- are fields of the object, as SpectralNecromancer (a subclass) reaches them only through the
-- methods it inherits. Checked by tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Necromancer = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Necromancer", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Necromancer$Hunting", Mob.Hunting))
Necromancer.Hunting = Hunting

function Necromancer:init()
	Mob.init(self)
	self.spriteClass = J.NecromancerSprite

	self.HT = 40
	self.HP = self.HT
	self._defenseSkill = 14

	self.EXP = 7
	self.maxLvl = 14

	self.loot = J.PotionOfHealing
	self._lootChance = f32(0.2) --see lootChance()

	self._properties:add(J.Char.Property.UNDEAD)

	self.HUNTING = Class.make(Hunting, self)

	self.summoning = false
	self.summoningPos = -1

	self.firstSummon = true

	self.mySkeleton = nil :: any
	self.storedSkeletonID = -1
end

function Necromancer:act(): boolean
	if self.summoning and self.state ~= self.HUNTING then
		self.summoning = false
		if Class.isA(self.sprite, J.NecromancerSprite) then
			self.sprite:cancelSummoning()
		end
	end
	return Mob.act(self)
end

function Necromancer:aggro(ch: any)
	Mob.aggro(self, ch)
	local mySkeleton = self.mySkeleton
	if
		mySkeleton ~= nil
		and mySkeleton:isAlive()
		and J.Dungeon.level.mobs:contains(mySkeleton)
		and mySkeleton.alignment == self.alignment
	then
		mySkeleton:aggro(ch)
	end
end

function Necromancer:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 5)
end

function Necromancer:lootChance(): number
	return f32(Mob.lootChance(self) * f32(f32(6 - J.Dungeon.LimitedDrops.NECRO_HP.count) / 6))
end

function Necromancer:createLoot(): any
	J.Dungeon.LimitedDrops.NECRO_HP.count += 1
	return Mob.createLoot(self)
end

function Necromancer:die(cause: any)
	if self.storedSkeletonID ~= -1 then
		local ch = J.Actor.findById(self.storedSkeletonID)
		self.storedSkeletonID = -1
		if Class.isA(ch, Necromancer.NecroSkeleton) then
			self.mySkeleton = ch
		end
	end

	local mySkeleton = self.mySkeleton
	if mySkeleton ~= nil and mySkeleton:isAlive() and mySkeleton.alignment == self.alignment then
		mySkeleton:die(nil)
	end

	Mob.die(self, cause)
end

function Necromancer:canAttack(_enemy: any): boolean
	return false
end

local SUMMONING = "summoning"
local FIRST_SUMMON = "first_summon"
local SUMMONING_POS = "summoning_pos"
local MY_SKELETON = "my_skeleton"

function Necromancer:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(SUMMONING, self.summoning)
	bundle:put(FIRST_SUMMON, self.firstSummon)
	if self.summoning then
		bundle:put(SUMMONING_POS, self.summoningPos)
	end
	if self.mySkeleton ~= nil then
		bundle:put(MY_SKELETON, self.mySkeleton:id())
	elseif self.storedSkeletonID ~= -1 then
		bundle:put(MY_SKELETON, self.storedSkeletonID)
	end
end

function Necromancer:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.summoning = bundle:getBoolean(SUMMONING)
	if bundle:contains(FIRST_SUMMON) then
		self.firstSummon = bundle:getBoolean(FIRST_SUMMON)
	end
	if self.summoning then
		self.summoningPos = bundle:getInt(SUMMONING_POS)
	end
	if bundle:contains(MY_SKELETON) then
		self.storedSkeletonID = bundle:getInt(MY_SKELETON)
	end
end

function Necromancer:onZapComplete()
	local mySkeleton = self.mySkeleton
	if mySkeleton == nil or mySkeleton.sprite == nil or not mySkeleton:isAlive() then
		return
	end

	local Sample, Assets = J.Sample, J.Assets
	--heal skeleton first
	if mySkeleton.HP < mySkeleton.HT then
		if self.sprite.visible or mySkeleton.sprite.visible then
			self.sprite.parent:add(Class.make(J.Beam.HealthRay, self.sprite:center(), mySkeleton.sprite:center()))
			Sample.INSTANCE:play(Assets.Sounds.RAY)
		end

		mySkeleton.HP = math.min(mySkeleton.HP + mySkeleton.HT // 5, mySkeleton.HT)
		if mySkeleton.sprite.visible then
			mySkeleton.sprite:showStatusWithIcon(
				J.CharSprite.POSITIVE,
				tostring(mySkeleton.HT // 5),
				J.FloatingText.HEALING
			)
		end

	--otherwise give it adrenaline
	elseif mySkeleton:buff(J.Adrenaline) == nil then
		if self.sprite.visible or mySkeleton.sprite.visible then
			self.sprite.parent:add(Class.make(J.Beam.HealthRay, self.sprite:center(), mySkeleton.sprite:center()))
			Sample.INSTANCE:play(Assets.Sounds.RAY)
		end

		J.Buff.affect(mySkeleton, J.Adrenaline, 3)
	end

	self:next()
end

function Necromancer:summonMinion()
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	local Property = Char.Property
	local level = Dungeon.level
	local existing = Actor.findChar(self.summoningPos)
	if (existing ~= nil and existing ~= self.mySkeleton) or not level.passable[self.summoningPos] then
		local pushPos = self.pos
		for _, c in J.PathFinder.NEIGHBOURS8 do
			if
				Actor.findChar(self.summoningPos + c) == nil
				and level.passable[self.summoningPos + c]
				and (level.openSpace[self.summoningPos + c] or not Char.hasProp(
					Actor.findChar(self.summoningPos),
					Property.LARGE
				))
				and level:trueDistance(self.pos, self.summoningPos + c) > level:trueDistance(self.pos, pushPos)
			then
				pushPos = self.summoningPos + c
			end
		end

		--push enemy, or wait a turn if there is no valid pushing position
		if pushPos ~= self.pos then
			local ch = Actor.findChar(self.summoningPos)
			--no push if char is immovable, move our skeleton instead
			if ch == nil or Char.hasProp(ch, Property.IMMOVABLE) then
				self.summoningPos = pushPos
			else
				Actor.add(Class.make(J.Pushing, ch, ch.pos, pushPos))

				ch.pos = pushPos
				level:occupyCell(ch)
			end
		else
			--attempt to damage the blocker in addition to waiting
			local blocker = Actor.findChar(self.summoningPos)
			if blocker ~= nil and blocker.alignment ~= self.alignment then
				blocker:damage(J.Random.NormalIntRange(2, 10), Class.make(Necromancer.SummoningBlockDamage))
				if blocker == Dungeon.hero and not blocker:isAlive() then
					J.Badges.validateDeathFromEnemyMagic()
					Dungeon.fail(self)
					local Messages = J.Messages
					J.GLog.n(Messages.capitalize(Messages.get(Char, "kill", self:name())))
				end
			end

			self:spend(Actor.TICK)
			return
		end
	end

	self.firstSummon = false
	self.summoning = false

	if self.mySkeleton == nil or not self.mySkeleton:isActive() then
		self.mySkeleton = Class.make(Necromancer.NecroSkeleton)
		self.mySkeleton.pos = self.summoningPos
		J.GameScene.add(self.mySkeleton)
		level:occupyCell(self.mySkeleton)

		for _, b in self:buffs() do
			if b.revivePersists then
				J.Buff.affect(self.mySkeleton, Class.of(b))
			end
		end
	else
		J.ScrollOfTeleportation.appear(self.mySkeleton, self.summoningPos)
	end
	self.sprite:finishSummoning()
end

local SummoningBlockDamage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Necromancer$SummoningBlockDamage")
Necromancer.SummoningBlockDamage = SummoningBlockDamage

-- ---------- Necromancer.Hunting (private) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon, Actor, Char, PathFinder = J.Dungeon, J.Actor, J.Char, J.PathFinder
	local Property = Char.Property
	local level = Dungeon.level
	mob.enemySeen = enemyInFOV

	if mob.enemySeen then
		mob.target = mob.enemy.pos
	end

	if mob.storedSkeletonID ~= -1 then
		local ch = Actor.findById(mob.storedSkeletonID)
		mob.storedSkeletonID = -1
		if Class.isA(ch, Necromancer.NecroSkeleton) then
			mob.mySkeleton = ch
		end
	end

	if mob.summoning then
		mob:summonMinion()
		return true
	end

	if
		mob.mySkeleton ~= nil
		and (
			not mob.mySkeleton:isAlive()
			or not level.mobs:contains(mob.mySkeleton)
			or mob.mySkeleton.alignment ~= mob.alignment
		)
	then
		mob.mySkeleton = nil
	end

	local enemy = mob.enemy
	--if enemy is seen, and enemy is within range, and we have no skeleton, summon a skeleton!
	if mob.enemySeen and level:distance(mob.pos, enemy.pos) <= 4 and mob.mySkeleton == nil then
		mob.summoningPos = -1

		--we can summon around blocking terrain, but not through it, except unlocked doors
		local BArray = J.BArray
		local passable = BArray.not_(level.solid, nil)
		BArray.or_(level.passable, passable, passable)
		PathFinder.buildDistanceMap(mob.pos, passable, level:distance(mob.pos, enemy.pos) + 3)

		for _, c in PathFinder.NEIGHBOURS8 do
			if
				Actor.findChar(enemy.pos + c) == nil
				and PathFinder.distance[enemy.pos + c] ~= Jm.INT_MAX
				and level.passable[enemy.pos + c]
				and (not Char.hasProp(mob, Property.LARGE) or level.openSpace[enemy.pos + c])
				and mob.fieldOfView[enemy.pos + c]
				and level:trueDistance(mob.pos, enemy.pos + c) < level:trueDistance(mob.pos, mob.summoningPos)
			then
				mob.summoningPos = enemy.pos + c
			end
		end

		if mob.summoningPos ~= -1 then
			mob.summoning = true
			mob.sprite:zap(mob.summoningPos)

			if level.heroFOV[mob.pos] or level.heroFOV[mob.summoningPos] then
				Dungeon.hero:interrupt()
			end

			mob:spend(if mob.firstSummon then Actor.TICK else 2 * Actor.TICK)
		else
			--wait for a turn
			mob:spend(Actor.TICK)
		end

		return true
	--otherwise, if enemy is seen, and we have a skeleton...
	elseif mob.enemySeen and mob.mySkeleton ~= nil then
		mob:spend(Actor.TICK)

		local mySkeleton = mob.mySkeleton
		local teleporting = false
		--teleport our skeleton to the enemy if..
		--we can't see it
		if not mob.fieldOfView[mySkeleton.pos] then
			teleporting = true

		--it has a relatively long path to reach the hero (e.g. it's blocked in a tunnelway)
		elseif not mySkeleton:canAttack(enemy) then
			local skelePath = Dungeon.findPath(mySkeleton, enemy.pos, level.passable, mob.fieldOfView, true)

			if
				skelePath == nil
				or (skelePath:size() > 2 * level:distance(mob.pos, enemy.pos) and skelePath:size() >= 4)
			then
				teleporting = true
			end
		end

		if teleporting then
			--teleport them to the closest spot next to the enemy that can be seen
			if not level:adjacent(mySkeleton.pos, enemy.pos) then
				local telePos = -1
				for _, c in PathFinder.NEIGHBOURS8 do
					if
						Actor.findChar(enemy.pos + c) == nil
						and level.passable[enemy.pos + c]
						and mob.fieldOfView[enemy.pos + c]
						and (level.openSpace[enemy.pos + c] or not Char.hasProp(mySkeleton, Property.LARGE))
						and level:trueDistance(mob.pos, enemy.pos + c) < level:trueDistance(mob.pos, telePos)
					then
						telePos = enemy.pos + c
					end
				end

				if telePos ~= -1 then
					if mob.sprite ~= nil and mob.sprite.visible then
						mob.summoning = true
						mob.summoningPos = telePos
						mob.sprite:zap(telePos)
						if level.heroFOV[mob.pos] or level.heroFOV[mob.summoningPos] then
							Dungeon.hero:interrupt()
						end
						mob:spend(Actor.TICK) --2 ticks total, it can't be the first summon
					end
				end
			end

			return true
		else
			--zap skeleton
			if mySkeleton.HP < mySkeleton.HT or mySkeleton:buff(J.Adrenaline) == nil then
				if mob.sprite ~= nil and mob.sprite.visible then
					mob.sprite:zap(mySkeleton.pos)
					return false
				else
					mob:onZapComplete()
				end
			end
		end

		return true

	--otherwise, default to regular hunting behaviour
	else
		return Mob.Hunting.act(self, enemyInFOV, justAlerted)
	end
end

-- ---------- Necromancer.NecroSkeleton (public static) ----------

local Skeleton = J.Skeleton
local NecroSkeleton =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Necromancer$NecroSkeleton", Skeleton)
Necromancer.NecroSkeleton = NecroSkeleton

function NecroSkeleton:init()
	Skeleton.init(self)
	self.state = self.WANDERING

	self.spriteClass = NecroSkeleton.NecroSkeletonSprite

	--no loot or exp
	self.maxLvl = -5

	--20/25 health to start
	self.HP = 20
end

function NecroSkeleton:spawningWeight(): number
	return 0
end

-- ---------- Necromancer.NecroSkeleton.NecroSkeletonSprite (public static) ----------

local SkeletonSprite = J.SkeletonSprite
local NecroSkeletonSprite = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Necromancer$NecroSkeleton$NecroSkeletonSprite",
	SkeletonSprite
)
NecroSkeleton.NecroSkeletonSprite = NecroSkeletonSprite

function NecroSkeletonSprite:init()
	SkeletonSprite.init(self)
	self:brightness(f32(0.75))
end

function NecroSkeletonSprite:resetColor()
	SkeletonSprite.resetColor(self)
	self:brightness(f32(0.75))
end

return Necromancer
