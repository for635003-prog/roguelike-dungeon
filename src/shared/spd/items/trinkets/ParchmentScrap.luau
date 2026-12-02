-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/ParchmentScrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trinket = J.Trinket
local ParchmentScrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ParchmentScrap", Trinket)

function ParchmentScrap:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.PARCHMENT_SCRAP or 0
end

function ParchmentScrap:upgradeEnergyCost(): number
	--6 -> 10(16) -> 15(31) -> 20(51)
	return 10 + 5 * self:level()
end

function ParchmentScrap:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Jm.toInt(ParchmentScrap.enchantChanceMultiplier(self:buffedLvl())),
			Messages.decimalFormat("#.##", ParchmentScrap.curseChanceMultiplier(self:buffedLvl()))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Jm.toInt(ParchmentScrap.enchantChanceMultiplier(0)),
			Messages.decimalFormat("#.##", ParchmentScrap.curseChanceMultiplier(0))
		)
	end
end

function ParchmentScrap.enchantChanceMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ParchmentScrap)
	end
	if level == 0 then
		return 2
	elseif level == 1 then
		return 4
	elseif level == 2 then
		return 7
	elseif level == 3 then
		return 10
	else
		return 1
	end
end

function ParchmentScrap.curseChanceMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ParchmentScrap)
	end
	if level == 0 then
		return 1.5
	elseif level == 1 then
		return 2
	elseif level == 2 then
		return 1
	elseif level == 3 then
		return 0
	else
		return 1
	end
end

return ParchmentScrap
