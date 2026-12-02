-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Skeleton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- TargetHealthIndicator.instance is read only when it exists, as Char.defenseProc does. Checked by tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Skeleton = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Skeleton", Mob)

function Skeleton:init()
	Mob.init(self)
	self.spriteClass = J.SkeletonSprite

	self.HT = 25
	self.HP = self.HT
	self._defenseSkill = 9

	self.EXP = 5
	self.maxLvl = 10

	self.loot = J.Generator.Category.WEAPON
	self._lootChance = f32(0.1667) --by default, see lootChance()

	local Property = J.Char.Property
	self._properties:add(Property.UNDEAD)
	self._properties:add(Property.INORGANIC)
end

function Skeleton:damageRoll(): number
	return J.Random.NormalIntRange(2, 10)
end

function Skeleton:die(cause: any)
	Mob.die(self, cause)

	if cause == J.Chasm then
		return
	end

	local Dungeon, Random = J.Dungeon, J.Random
	local Talent = J.Talent
	local heroKilled = false
	local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
	for i = 0, NEIGHBOURS8.length - 1 do
		local ch = J.Actor.findChar(self.pos + NEIGHBOURS8[i])
		if ch ~= nil and ch:isAlive() then
			local damage = Jm.round(Random.NormalIntRange(6, 12))
			damage = Jm.round(f32(damage * J.AscensionChallenge.statModifier(self)))

			--all sources of DR are 2x effective vs. bone explosion
			--this does not consume extra uses of rock armor and earthroot armor

			local rockArmor = ch:buff(J.WandOfLivingEarth.RockArmor)
			if rockArmor ~= nil then
				local preDmg = damage
				damage = rockArmor:absorb(damage)
				damage = Jm.i32(damage * Jm.round(f32(damage / preDmg))) --apply the % reduction twice
			end

			local armor = ch:buff(J.Earthroot.Armor)
			if damage > 0 and armor ~= nil then
				local preDmg = damage
				damage = armor:absorb(damage)
				damage -= (preDmg - damage) --apply the flat reduction twice
			end

			if ch:buff(J.MagicImmune) == nil then
				local shield = ch:buff(J.ShieldOfLight.ShieldOfLightTracker)
				if shield ~= nil and shield.object == self:id() then
					local min = 1 + Dungeon.hero:pointsInTalent(Talent.SHIELD_OF_LIGHT)
					damage -= Random.NormalIntRange(min, 2 * min)
					damage -= Random.NormalIntRange(min, 2 * min) --apply twice
					damage = math.max(damage, 0)
				elseif
					ch == Dungeon.hero
					and Dungeon.hero.heroClass ~= J.HeroClass.CLERIC
					and Dungeon.hero:hasTalent(Talent.SHIELD_OF_LIGHT)
					and J.TargetHealthIndicator.instance ~= nil
					and J.TargetHealthIndicator.instance:target() == self
				then
					--33/50%
					if Random.Int(6) < 1 + Dungeon.hero:pointsInTalent(Talent.SHIELD_OF_LIGHT) then
						damage -= 2 --doubled
					end
				end

				if ch:buff(J.HolyWard.HolyArmBuff) ~= nil then
					--doubled
					damage -= if Dungeon.hero.subClass == J.HeroSubClass.PALADIN then 6 else 2
				end
			end

			--apply DR twice (with 2 rolls for more consistency)
			damage = math.max(0, damage - (ch:drRoll() + ch:drRoll()))
			ch:damage(damage, self)
			if ch == Dungeon.hero and not ch:isAlive() then
				heroKilled = true
			end
		end
	end

	if Dungeon.level.heroFOV[self.pos] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.BONES)
	end

	if heroKilled then
		Dungeon.fail(self)
		J.GLog.n(J.Messages.get(self, "explo_kill"))
	end
end

function Skeleton:lootChance(): number
	--each drop makes future drops 1/3 as likely
	-- so loot chance looks like: 1/6, 1/18, 1/54, 1/162, etc.
	return f32(Mob.lootChance(self) * f32(f32(1 / 3) ^ J.Dungeon.LimitedDrops.SKELE_WEP.count))
end

function Skeleton:createLoot(): any
	J.Dungeon.LimitedDrops.SKELE_WEP.count += 1
	return Mob.createLoot(self)
end

function Skeleton:attackSkill(_target: any): number
	return 12
end

function Skeleton:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 5)
end

return Skeleton
