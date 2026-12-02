-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Guard.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Hunting is `Guard.Hunting` (docs/PORTING.md section 9, Mob's states); the private
-- chain() and pullEnemy() are methods. Checked by tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Guard = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Guard", Mob)

local Hunting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Guard$Hunting", Mob.Hunting))
Guard.Hunting = Hunting

function Guard:init()
	Mob.init(self)
	--they can only use their chains once
	self.chainsUsed = false

	self.spriteClass = J.GuardSprite

	self.HT = 40
	self.HP = self.HT
	self._defenseSkill = 10

	self.EXP = 7
	self.maxLvl = 14

	self.loot = J.Generator.Category.ARMOR
	self._lootChance = f32(0.2) --by default, see lootChance()

	self._properties:add(J.Char.Property.UNDEAD)

	self.HUNTING = Class.make(Hunting, self)
end

function Guard:damageRoll(): number
	return J.Random.NormalIntRange(4, 12)
end

function Guard:chain(target: number): boolean
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	local Property = Char.Property
	local enemy = self.enemy
	if self.chainsUsed or enemy:properties():contains(Property.IMMOVABLE) then
		return false
	end

	local Ballistica = J.Ballistica
	local chain = Class.make(Ballistica, self.pos, target, Ballistica.PROJECTILE)

	if chain.collisionPos ~= enemy.pos or chain.path:size() < 2 or Dungeon.level.pit[chain.path:get(1)] then
		return false
	else
		local newPos = -1
		for _, i in chain:subPath(1, chain.dist) do
			--find the closest position to the guard that's open for the target
			if
				not Dungeon.level.solid[i]
				and Actor.findChar(i) == nil
				and (Dungeon.level.openSpace[i] or not Char.hasProp(enemy, Property.LARGE))
			then
				newPos = i
				break
			end
		end

		if newPos == -1 then
			return false
		else
			local newPosFinal = newPos
			self.target = newPos

			if self.sprite.visible or enemy.sprite.visible then
				self:yell(J.Messages.get(self, "scorpion"))
				Class.make(J.Item):throwSound()
				J.Sample.INSTANCE:play(J.Assets.Sounds.CHAINS)
				self.sprite.parent:add(
					Class.make(
						J.Chains,
						self.sprite:center(),
						enemy.sprite:destinationCenter(),
						J.Effects.Type.CHAIN,
						function()
							Actor.add(Class.make(J.Pushing, enemy, enemy.pos, newPosFinal, function()
								self:pullEnemy(enemy, newPosFinal)
							end))
							self:next()
						end
					)
				)
			else
				self:pullEnemy(enemy, newPos)
			end
		end
	end
	self.chainsUsed = true
	return true
end

function Guard:pullEnemy(enemy: any, pullPos: number)
	local Dungeon = J.Dungeon
	enemy.pos = pullPos
	enemy.sprite:place(pullPos)
	Dungeon.level:occupyCell(enemy)
	J.Buff.prolong(enemy, J.Cripple, 4)
	if enemy == Dungeon.hero then
		Dungeon.hero:interrupt()
		Dungeon.observe()
		J.GameScene.updateFog()
	else
		enemy.sprite.visible = Dungeon.level.heroFOV[pullPos]
	end
end

function Guard:attackSkill(_target: any): number
	return 12
end

function Guard:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 7)
end

function Guard:lootChance(): number
	--each drop makes future drops 1/3 as likely
	-- so loot chance looks like: 1/5, 1/15, 1/45, 1/135, etc.
	return f32(Mob.lootChance(self) * f32(f32(1 / 3) ^ J.Dungeon.LimitedDrops.GUARD_ARM.count))
end

function Guard:createLoot(): any
	J.Dungeon.LimitedDrops.GUARD_ARM.count += 1
	return Mob.createLoot(self)
end

local CHAINSUSED = "chainsused"

function Guard:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(CHAINSUSED, self.chainsUsed)
end

function Guard:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.chainsUsed = bundle:getBoolean(CHAINSUSED)
end

-- ---------- Guard.Hunting (private) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	mob.enemySeen = enemyInFOV

	if
		not mob.chainsUsed
		and enemyInFOV
		and not mob:isCharmedBy(mob.enemy)
		and not mob:canAttack(mob.enemy)
		and J.Dungeon.level:distance(mob.pos, mob.enemy.pos) < 5
		and mob:chain(mob.enemy.pos)
	then
		return not (mob.sprite.visible or mob.enemy.sprite.visible)
	else
		return Mob.Hunting.act(self, enemyInFOV, justAlerted)
	end
end

return Guard
