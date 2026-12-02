-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/RunicBlade.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sprite's attack callback is a plain function (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local RunicBlade = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.RunicBlade", MeleeWeapon)

function RunicBlade:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.RUNIC_BLADE or 0
	self._hitSound = J.Assets.Sounds.HIT_SLASH
	self.hitSoundPitch = 1

	self.tier = 4
end

--Essentially it's a tier 4 weapon, with tier 3 base max damage, and tier 5 scaling.
--equal to tier 4 in damage at +5
function RunicBlade:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return 5 * self.tier --20 base, down from 25
		+ Jm.round(lvl * (self.tier + 2)) --+6 per level, up from +5
end

function RunicBlade:targetingPrompt(): string?
	return J.Messages.get(self, "prompt")
end

function RunicBlade:duelistAbility(hero: any, target: number?)
	if target == nil then
		return
	end

	local GLog = J.GLog
	local Messages = J.Messages
	local enemy = J.Actor.findChar(target)
	if enemy == nil or enemy == hero or hero:isCharmedBy(enemy) or not J.Dungeon.level.heroFOV[target] then
		GLog.w(Messages.get(self, "ability_no_target"))
		return
	end

	--we apply here because of projecting
	local tracker = J.Buff.affect(hero, RunicBlade.RunicSlashTracker)
	tracker.boost = f32(3 + f32(f32(0.50) * self:buffedLvl()))
	hero.belongings.abilityWeapon = self
	if not hero:canAttack(enemy) then
		GLog.w(Messages.get(self, "ability_target_range"))
		tracker:detach()
		hero.belongings.abilityWeapon = nil
		return
	end
	hero.belongings.abilityWeapon = nil

	hero.sprite:attack(enemy.pos, function()
		self:beforeAbilityUsed(hero, enemy)
		J.AttackIndicator.target(enemy)
		if hero:attack(enemy, 1, 0, J.Char.INFINITE_ACCURACY) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG)
			if not enemy:isAlive() then
				self.onAbilityKill(hero, enemy)
			end
		end
		tracker:detach()
		J.Invisibility.dispel()
		hero:spendAndNext(hero:attackDelay())
		self:afterAbilityUsed(hero)
	end)
end

function RunicBlade:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 300 + 50 * self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 300)
	end
end

function RunicBlade:upgradeAbilityStat(level: number): string?
	return "+" .. string.format("%d", 300 + 50 * level) .. "%"
end

-- ---------- RunicSlashTracker ----------

local FlavourBuff = J.FlavourBuff
local RunicSlashTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.RunicBlade$RunicSlashTracker", FlavourBuff)
RunicBlade.RunicSlashTracker = RunicSlashTracker

function RunicSlashTracker:init()
	FlavourBuff.init(self)
	self.boost = 2
end

return RunicBlade
