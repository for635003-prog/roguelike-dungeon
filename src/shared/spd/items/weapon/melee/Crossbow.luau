-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Crossbow.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- dartMin()/dartMin(lvl) and dartMax()/dartMax(lvl) are one method each: no level is buffedLvl()
-- (docs/PORTING.md section 9). The anonymous Actor of accuracyFactor is an Actor with act assigned
-- on it (section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local MeleeWeapon = J.MeleeWeapon
local Crossbow = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Crossbow", MeleeWeapon)

function Crossbow:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.CROSSBOW or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = 1

	--check Dart.class for additional properties
	self.tier = 4
end

function Crossbow:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if MeleeWeapon.doUnequip(self, hero, collect, single) then
		if
			hero:buff(Crossbow.ChargedShot) ~= nil
			and not Class.isA(hero.belongings:weapon(), Crossbow)
			and not Class.isA(hero.belongings:secondWep(), Crossbow)
		then
			--clear charged shot if no crossbow is equipped
			hero:buff(Crossbow.ChargedShot):detach()
		end
		return true
	else
		return false
	end
end

function Crossbow:accuracyFactor(owner: any, target: any): number
	if owner:buff(Crossbow.ChargedShot) ~= nil then
		local Actor = J.Actor
		local a = Class.make(Actor)
		a._actPriority = Actor.VFX_PRIO
		a.act = function(this: any): boolean
			if Class.isA(owner, J.Hero) and not target:isAlive() then
				self.onAbilityKill(owner, target)
			end
			Actor.remove(this)
			return true
		end
		Actor.add(a)
		return math.huge
	else
		return MeleeWeapon.accuracyFactor(self, owner, target)
	end
end

function Crossbow:proc(attacker: any, defender: any, damage: number): number
	local dmg = MeleeWeapon.proc(self, attacker, defender, damage)

	local Dungeon = J.Dungeon
	--stronger elastic effect
	if
		attacker == Dungeon.hero
		and Dungeon.hero:buff(Crossbow.ChargedShot) ~= nil
		--not proccing from a dart
		and Dungeon.hero.belongings:attackingWeapon() == self
	then
		local Ballistica = J.Ballistica
		--trace a ballistica to our target (which will also extend past them
		local trajectory = Class.make(Ballistica, attacker.pos, defender.pos, Ballistica.STOP_TARGET)
		--trim it to just be the part that goes past them
		trajectory = Class.make(
			Ballistica,
			trajectory.collisionPos,
			trajectory.path:get(trajectory.path:size() - 1),
			Ballistica.PROJECTILE
		)
		--knock them back along that ballistica
		J.WandOfBlastWave.throwChar(defender, trajectory, 4, true, true, self)
		attacker:buff(Crossbow.ChargedShot):detach()
	end
	return dmg
end

function Crossbow:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --20 base, down from 25
		+ lvl * self.tier --+4 per level, down from +5
end

-- dartMin(), and dartMin(lvl)
function Crossbow:dartMin(lvl: number?): number
	if lvl == nil then
		return self:dartMin(self:buffedLvl())
	end
	return 4 --4 base, up from dart base of 1
		+ lvl --+1 per level
end

-- dartMax(), and dartMax(lvl)
function Crossbow:dartMax(lvl: number?): number
	if lvl == nil then
		return self:dartMax(self:buffedLvl())
	end
	return 12 --12 base, up from dart base of 2
		+ 3 * lvl --+3 per crossbow level
end

function Crossbow:statsInfo(): string
	if self:isIdentified() then
		return J.Messages.get(self, "stats_desc", self:dartMin(), self:dartMax())
	else
		return J.Messages.get(self, "typical_stats_desc", self:dartMin(0), self:dartMax(0))
	end
end

function Crossbow:duelistAbility(hero: any, _target: number?)
	if hero:buff(Crossbow.ChargedShot) ~= nil then
		J.GLog.w(J.Messages.get(self, "ability_cant_use"))
		return
	end

	self:beforeAbilityUsed(hero, nil)
	J.Buff.affect(hero, Crossbow.ChargedShot)
	hero.sprite:operate(hero.pos)
	hero:next()
	self:afterAbilityUsed(hero)
end

function Crossbow:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 3 + self:buffedLvl(), 3 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 3, 3)
	end
end

function Crossbow:upgradeAbilityStat(level: number): string?
	return string.format("%d", 3 + level)
end

-- ---------- ChargedShot ----------

local Buff = J.Buff
local ChargedShot = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Crossbow$ChargedShot", Buff)
Crossbow.ChargedShot = ChargedShot

function ChargedShot:init()
	Buff.init(self)
	self.announced = true
	self.type = Buff.buffType.POSITIVE
end

function ChargedShot:icon(): number
	return J.BuffIndicator.DUEL_XBOW
end

return Crossbow
