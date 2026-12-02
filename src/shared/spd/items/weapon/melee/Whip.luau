-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Whip.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Whip = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Whip", MeleeWeapon)

function Whip:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.WHIP or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = f32(1.1)

	self.tier = 3
	self.RCH = 3 --lots of extra reach
end

function Whip:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 5 * self.tier --15 base, down from 20
		+ lvl * self.tier --+3 per level, down from +4
end

function Whip:duelistAbility(hero: any, _target: number?)
	local Dungeon = J.Dungeon
	local Char = J.Char
	local targets = Class.make(J.ArrayList)
	local closest = nil

	hero.belongings.abilityWeapon = self
	for _, ch in J.Actor.chars() do
		if
			ch.alignment == Char.Alignment.ENEMY
			and not hero:isCharmedBy(ch)
			and Dungeon.level.heroFOV[ch.pos]
			and hero:canAttack(ch)
		then
			targets:add(ch)
			if
				closest == nil
				or Dungeon.level:trueDistance(hero.pos, closest.pos) > Dungeon.level:trueDistance(hero.pos, ch.pos)
			then
				closest = ch
			end
		end
	end
	hero.belongings.abilityWeapon = nil

	if targets:isEmpty() then
		J.GLog.w(J.Messages.get(self, "ability_no_target"))
		return
	end

	self:throwSound()
	local finalClosest = closest
	hero.sprite:attack(hero.pos, function()
		self:beforeAbilityUsed(hero, finalClosest)
		for _, ch in targets do
			--ability does no extra damage
			hero:attack(ch, 1, 0, Char.INFINITE_ACCURACY)
			if not ch:isAlive() then
				self.onAbilityKill(hero, ch)
			end
		end

		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		self:afterAbilityUsed(hero)
	end)
end

function Whip:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(
			self,
			"ability_desc",
			self.augment:damageFactor(self:min()),
			self.augment:damageFactor(self:max())
		)
	else
		return J.Messages.get(self, "typical_ability_desc", self:min(0), self:max(0))
	end
end

function Whip:upgradeAbilityStat(level: number): string?
	return string.format("%d", self.augment:damageFactor(self:min(level)))
		.. "-"
		.. string.format("%d", self.augment:damageFactor(self:max(level)))
end

return Whip
