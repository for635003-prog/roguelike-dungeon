-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Rapier.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's jump and attack callbacks are plain functions (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Rapier = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Rapier", MeleeWeapon)

function Rapier:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.RAPIER or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = f32(1.3)

	self.tier = 1

	self.bones = false
end

function Rapier:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 4 * (self.tier + 1) --8 base, down from 10
		+ lvl * (self.tier + 1) --scaling unchanged
end

function Rapier:defenseFactor(_owner: any): number
	return 1 --1 extra defence
end

function Rapier:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function Rapier:duelistAbility(hero: any, target: number?)
	--+(5+1.5*lvl) damage, roughly +111% base damage, +100% scaling
	local dmgBoost = self.augment:damageFactor(5 + Jm.round(f32(1.5 * self:buffedLvl())))
	Rapier.lungeAbility(hero, target, 1, dmgBoost, self)
end

function Rapier:abilityInfo(): string
	local dmgBoost = if self.levelKnown then 5 + Jm.round(f32(1.5 * self:buffedLvl())) else 5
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

function Rapier:upgradeAbilityStat(level: number): string?
	local dmgBoost = 5 + Jm.round(f32(1.5 * level))
	return string.format("%d", self.augment:damageFactor(self:min(level) + dmgBoost))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level) + dmgBoost))
end

function Rapier.lungeAbility(hero: any, target: number?, dmgMulti: number, dmgBoost: number, wep: any)
	if target == nil then
		return
	end

	local Actor = J.Actor
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local level = Dungeon.level
	local enemy = Actor.findChar(target)
	--duelist can lunge out of her FOV, but this wastes the ability instead of cancelling if there is no target
	if level.heroFOV[target] then
		if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) then
			GLog.w(Messages.get(wep, "ability_no_target"))
			return
		end
	end

	if
		hero.rooted
		or level:distance(hero.pos, target) < 2
		or level:distance(hero.pos, target) - 1 > wep:reachFactor(hero)
	then
		GLog.w(Messages.get(wep, "ability_target_range"))
		if hero.rooted then
			J.PixelScene.shake(1, 1)
		end
		return
	end

	local lungeCell = -1
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if
			level:distance(hero.pos + i, target) <= wep:reachFactor(hero)
			and Actor.findChar(hero.pos + i) == nil
			and (level.passable[hero.pos + i] or (level.avoid[hero.pos + i] and hero.flying))
		then
			if lungeCell == -1 or level:trueDistance(hero.pos + i, target) < level:trueDistance(lungeCell, target) then
				lungeCell = hero.pos + i
			end
		end
	end

	if lungeCell == -1 then
		GLog.w(Messages.get(wep, "ability_target_range"))
		return
	end

	local dest = lungeCell

	hero:busy()
	J.Sample.INSTANCE:play(J.Assets.Sounds.MISS)
	hero.sprite:jump(hero.pos, dest, 0, f32(0.1), function()
		if Dungeon.level.map[hero.pos] == J.Terrain.OPEN_DOOR then
			J.Door.leave(hero.pos)
		end
		hero.pos = dest
		Dungeon.level:occupyCell(hero)
		Dungeon.observe()

		hero.belongings.abilityWeapon = wep --set this early to we can check canAttack
		if enemy ~= nil and hero:canAttack(enemy) then
			hero.sprite:attack(enemy.pos, function()
				wep:beforeAbilityUsed(hero, enemy)
				J.AttackIndicator.target(enemy)
				if hero:attack(enemy, dmgMulti, dmgBoost, J.Char.INFINITE_ACCURACY) then
					J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
					if not enemy:isAlive() then
						wep.onAbilityKill(hero, enemy)
					end
				end
				J.Invisibility.dispel()
				hero:spendAndNext(hero:attackDelay())
				wep:afterAbilityUsed(hero)
			end)
		else
			--spends charge but otherwise does not count as an ability use
			local charger = J.Buff.affect(hero, MeleeWeapon.Charger)
			charger.partialCharge = f32(charger.partialCharge - 1)
			while charger.partialCharge < 0 and charger.charges > 0 do
				charger.charges -= 1
				charger.partialCharge = f32(charger.partialCharge + 1)
			end
			hero.belongings.abilityWeapon = nil
			J.Item.updateQuickslot()
			GLog.w(Messages.get(Rapier, "ability_no_target"))
			hero:spendAndNext(f32(1 / hero:speed()))
		end
	end)
end

return Rapier
