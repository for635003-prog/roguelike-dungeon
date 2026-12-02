-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/VialOfBlood.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trinket = J.Trinket
local VialOfBlood = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.VialOfBlood", Trinket)

function VialOfBlood:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.BLOOD_VIAL or 0
end

function VialOfBlood:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function VialOfBlood:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Messages.decimalFormat("#.##", f32(100 * f32(VialOfBlood.totalHealMultiplier(self:buffedLvl()) - 1))),
			string.format("%d", VialOfBlood.maxHealPerTurn(self:buffedLvl()))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Messages.decimalFormat("#.##", f32(100 * f32(VialOfBlood.totalHealMultiplier(0) - 1))),
			string.format("%d", VialOfBlood.maxHealPerTurn(0))
		)
	end
end

function VialOfBlood.delayBurstHealing(): boolean
	return Trinket.trinketLevel(VialOfBlood) ~= -1
end

function VialOfBlood.bloodVialLevel(): number
	return Trinket.trinketLevel(VialOfBlood)
end

function VialOfBlood.totalHealMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(VialOfBlood)
	end
	if level == -1 then
		return 1
	else
		return f32(1 + f32(f32(0.125) * ((level :: number) + 1)))
	end
end

function VialOfBlood.maxHealPerTurn(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(VialOfBlood)
	end
	local hero = J.Dungeon.hero
	local maxHP = if hero == nil then 20 else hero.HT
	if level == -1 then
		return maxHP
	else
		if level == 1 then
			return 3 + Jm.round(f32(f32(0.10) * maxHP))
		elseif level == 2 then
			return 2 + Jm.round(f32(f32(0.07) * maxHP))
		elseif level == 3 then
			return 1 + Jm.round(f32(f32(0.05) * maxHP))
		else -- case 0: default:
			return 4 + Jm.round(f32(f32(0.15) * maxHP))
		end
	end
end

return VialOfBlood
