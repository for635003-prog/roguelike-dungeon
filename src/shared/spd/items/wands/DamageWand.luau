-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/DamageWand.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `min()`/`min(lvl)`, `max()`/`max(lvl)` and `damageRoll()`/`damageRoll(lvl)` are one method each:
-- no level is buffedLvl() (docs/PORTING.md section 9). A subclass defines `minAt(lvl)` and
-- `maxAt(lvl)`, the original's abstract min(int) and max(int).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Wand = J.Wand

--for wands that directly damage a target
--wands with AOE or circumstantial direct damage count here (e.g. fireblast, transfusion), but wands with indirect damage do not (e.g. corrosion)
local DamageWand = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.DamageWand", Wand)

-- min() and min(lvl)
function DamageWand:min(lvl: number?): number
	return self:minAt(if lvl == nil then self:buffedLvl() else lvl)
end

function DamageWand:minAt(_lvl: number): number
	error("DamageWand.min(int) is abstract")
end

-- max() and max(lvl)
function DamageWand:max(lvl: number?): number
	return self:maxAt(if lvl == nil then self:buffedLvl() else lvl)
end

function DamageWand:maxAt(_lvl: number): number
	error("DamageWand.max(int) is abstract")
end

-- damageRoll() and damageRoll(lvl)
function DamageWand:damageRoll(lvl: number?): number
	if lvl == nil then
		lvl = self:buffedLvl()
	end
	local dmg = J.Hero.heroDamageIntRange(self:min(lvl), self:max(lvl))
	local emp = J.Dungeon.hero:buff(J.WandEmpower)
	if emp ~= nil then
		dmg += emp.dmgBoost
		emp.left -= 1
		if emp.left <= 0 then
			emp:detach()
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG, 0.75, 1.2)
	end
	return dmg
end

function DamageWand:statsDesc(): string
	if self.levelKnown then
		return J.Messages.get(self, "stats_desc", self:min(), self:max())
	else
		return J.Messages.get(self, "stats_desc", self:min(0), self:max(0))
	end
end

function DamageWand:upgradeStat1(level: number): string?
	return tostring(self:min(level)) .. "-" .. tostring(self:max(level))
end

return DamageWand
