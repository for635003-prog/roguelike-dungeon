-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/Greatshield.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- DRMax() and DRMax(lvl) are one method: no level is buffedLvl() (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local Greatshield = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.Greatshield", MeleeWeapon)

function Greatshield:init()
	MeleeWeapon.init(self)
	self._image = J.ItemSpriteSheet.GREATSHIELD or 0

	self.tier = 5
end

function Greatshield:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(3 * (self.tier + 1))) --18 base, down from 20
		+ lvl * (self.tier - 1) --+3 per level, down from +6
end

function Greatshield:defenseFactor(_owner: any): number
	return self:DRMax()
end

-- DRMax(), and DRMax(lvl): 6 extra defence, plus 2 per level
function Greatshield:DRMax(lvl: number?): number
	if lvl == nil then
		return self:DRMax(self:buffedLvl())
	end
	return 6 + 2 * lvl
end

function Greatshield:statsInfo(): string
	if self:isIdentified() then
		return J.Messages.get(self, "stats_desc", 6 + 2 * self:buffedLvl())
	else
		return J.Messages.get(self, "typical_stats_desc", 6)
	end
end

function Greatshield:duelistAbility(hero: any, _target: number?)
	J.RoundShield.guardAbility(hero, 3 + self:buffedLvl(), self)
end

function Greatshield:abilityInfo(): string
	if self.levelKnown then
		return J.Messages.get(self, "ability_desc", 3 + self:buffedLvl())
	else
		return J.Messages.get(self, "typical_ability_desc", 3)
	end
end

function Greatshield:upgradeAbilityStat(level: number): string?
	return string.format("%d", 3 + level)
end

return Greatshield
