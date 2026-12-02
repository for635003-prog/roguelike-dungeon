-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Spear.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Spear = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Spear", MeleeWeapon)

function Spear:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.SPEAR or 0
	self._hitSound = J.Assets.Sounds.HIT_STAB
	self.hitSoundPitch = f32(0.9)

	self.tier = 2
	self.DLY = f32(1.5) --0.67x speed
	self.RCH = 2 --extra reach
end

function Spear:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(f32(6.67) * (self.tier + 1))) --20 base, up from 15
		+ lvl * Jm.round(f32(f32(1.33) * (self.tier + 1))) --+4 per level, up from +3
end

function Spear:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Spear:duelistAbility(hero: any, target: number?)
	--+(9+2*lvl) damage, roughly +83% base damage, +80% scaling
	local dmgBoost = self.augment:damageFactor(9 + Jm.round(f32(2 * self:buffedLvl())))
	Spear.spikeAbility(hero, target, 1, dmgBoost, self)
end

function Spear:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 9 + Jm.round(f32(2 * self:buffedLvl())) else 9
	local Messages = J.Messages
	if self.levelKnown then
		return Messages.get(
			self,
			"ability_desc",
			self.augment:damageFactor(self:min() + dmgBoost),
			self.augment:damageFactor(self:max() + dmgBoost)
		)
	else
		return Messages.get(self, "typical_ability_desc", self:min(0) + dmgBoost, self:max(0) + dmgBoost)
	end
end

function Spear:upgradeAbilityStat(level: number): string?
	local dmgBoost = 9 + Jm.round(f32(2 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

function Spear.spikeAbility(hero: any, target: number?, dmgMulti: number, dmgBoost: number, wep: any)
	if target == nil then
		return
	end

	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local enemy = J.Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(wep, "ability_no_target"))
		return
	end

	hero.belongings.abilityWeapon = wep
	if not hero:canAttack(enemy) or Dungeon.level:adjacent(hero.pos, enemy.pos) then
		GLog.w(Messages.get(wep, "ability_target_range"))
		hero.belongings.abilityWeapon = nil
		return
	end
	hero.belongings.abilityWeapon = nil

	hero.sprite:attack(enemy.pos, function()
		wep:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)
		local oldPos = enemy.pos
		--do not push if enemy has moved, or another push is active (e.g. elastic)
		if hero:attack(enemy, dmgMulti, dmgBoost, J.Char.INFINITE_ACCURACY) then
			local Pushing = J.Pushing
			local pushing = Pushing.pushingExistsForChar(enemy)
			if enemy:isAlive() and enemy.pos == oldPos and not pushing then
				local Ballistica = J.Ballistica
				--trace a ballistica to our target (which will also extend past them
				local trajectory = Class.make(Ballistica, hero.pos, enemy.pos, Ballistica.STOP_TARGET)
				--trim it to just be the part that goes past them
				trajectory = Class.make(
					Ballistica,
					trajectory.collisionPos,
					trajectory.path:get(trajectory.path:size() - 1),
					Ballistica.PROJECTILE
				)
				--knock them back along that ballistica
				J.WandOfBlastWave.throwChar(enemy, trajectory, 1, true, false, hero)
			elseif not enemy:isAlive() then
				wep.onAbilityKill(hero, enemy)
			end
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
		end
		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		wep:afterAbilityUsed(hero)
	end)
end

return Spear
