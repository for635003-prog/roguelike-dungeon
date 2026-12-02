-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Warlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested DarkBolt (Warlock.DarkBolt, a plain marker class). Checked
-- against the compiled original by tests/spec/city_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Warlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Warlock", Mob)

local TIME_TO_ZAP = 1

function Warlock:init()
	Mob.init(self)
	self.spriteClass = J.WarlockSprite

	self.HT = 70
	self.HP = self.HT
	self._defenseSkill = 18

	self.EXP = 11
	self.maxLvl = 21

	self.loot = J.Generator.Category.POTION
	self._lootChance = f32(0.5)

	self._properties:add(J.Char.Property.UNDEAD)
end

function Warlock:damageRoll(): number
	return J.Random.NormalIntRange(12, 18)
end

function Warlock:attackSkill(_target: any): number
	return 25
end

function Warlock:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 8)
end

function Warlock:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Mob.canAttack(self, enemy)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
end

function Warlock:doAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	if
		J.Dungeon.level:adjacent(self.pos, enemy.pos)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos ~= enemy.pos
	then
		return Mob.doAttack(self, enemy)
	else
		if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
			self.sprite:zap(enemy.pos)
			return false
		else
			self:zap()
			return true
		end
	end
end

-- ---------- Warlock.DarkBolt (public static) ----------

--used so resistances can differentiate between melee and magical attacks
local DarkBolt = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Warlock$DarkBolt")
Warlock.DarkBolt = DarkBolt

function Warlock:zap()
	local Dungeon = J.Dungeon
	local Random = J.Random
	self:spend(TIME_TO_ZAP)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	if J.Char.hit(self, enemy, true) then
		--TODO would be nice for this to work on ghost/statues too
		if enemy == Dungeon.hero and Random.Int(2) == 0 then
			local Degrade = J.Degrade
			J.Buff.prolong(enemy, Degrade, Degrade.DURATION)
			J.Sample.INSTANCE:play(J.Assets.Sounds.DEGRADE)
		end

		local dmg = Random.NormalIntRange(12, 18)
		dmg = Jm.round(f32(dmg * J.AscensionChallenge.statModifier(self)))

		enemy:damage(dmg, Class.make(DarkBolt))

		if enemy == Dungeon.hero and not enemy:isAlive() then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(self, "bolt_kill"))
		end
	else
		enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
	end
end

function Warlock:onZapComplete()
	self:zap()
	self:next()
end

function Warlock:createLoot(): any
	local Dungeon, Random, Generator = J.Dungeon, J.Random, J.Generator
	local PotionOfHealing = J.PotionOfHealing

	-- 1/6 chance for healing, scaling to 0 over 8 drops
	if Random.Int(3) == 0 and Random.Int(8) > Dungeon.LimitedDrops.WARLOCK_HP.count then
		Dungeon.LimitedDrops.WARLOCK_HP.count += 1
		return Class.make(PotionOfHealing)
	else
		local i
		repeat
			i = Generator.randomUsingDefaults(Generator.Category.POTION)
		until not Class.isA(i, PotionOfHealing)
		return i
	end
end

return Warlock
