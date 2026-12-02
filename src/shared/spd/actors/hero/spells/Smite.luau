-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Smite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The attack is done in the sprite's attack callback, as the original's.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TargetedClericSpell = J.TargetedClericSpell
local Smite = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Smite", TargetedClericSpell)

local FlavourBuff = J.FlavourBuff
local SmiteTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Smite$SmiteTracker", FlavourBuff)
Smite.SmiteTracker = SmiteTracker

Smite.INSTANCE = Class.make(Smite)

function Smite:icon(): number
	return J.HeroIcon.SMITE
end

function Smite:targetingFlags(): number
	return J.Ballistica.STOP_TARGET --no auto-aim
end

function Smite:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local min = 5 + Dungeon.hero.lvl // 2
	local max = 10 + Dungeon.hero.lvl
	return Messages.get(self, "desc", min, max)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function Smite:chargeUse(_hero: any): number
	return 2
end

function Smite:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero.subClass == J.HeroSubClass.PALADIN
end

function Smite:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local enemy = J.Actor.findChar(target)
	if enemy == nil or enemy == hero then
		J.GLog.w(J.Messages.get(self, "no_target"))
		return
	end

	--we apply here because of projecting
	local tracker = J.Buff.affect(hero, SmiteTracker)
	if hero:isCharmedBy(enemy) or not J.Dungeon.level.heroFOV[target] or not hero:canAttack(enemy) then
		J.GLog.w(J.Messages.get(self, "invalid_enemy"))
		tracker:detach()
		return
	end

	hero.sprite:attack(enemy.pos, function()
		J.AttackIndicator.target(enemy)

		local accMult = 1
		local wep = hero.belongings:attackingWeapon()
		if not Class.isA(wep, J.Weapon) or wep:STRReq() <= hero:STR() then
			accMult = J.Char.INFINITE_ACCURACY
		end
		if hero:attack(enemy, 1, 0, accMult) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
			enemy.sprite:burst(0xFFFFFFFF, 10)
		end

		tracker:detach()
		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		self:onSpellCast(tome, hero)
	end)
end

function Smite.bonusDmg(attacker: any, defender: any): number
	local Char = J.Char
	local min = 5 + attacker.lvl // 2
	local max = 10 + attacker.lvl
	if Char.hasProp(defender, Char.Property.UNDEAD) or Char.hasProp(defender, Char.Property.DEMONIC) then
		return max
	else
		return J.Hero.heroDamageIntRange(min, max)
	end
end

return Smite
