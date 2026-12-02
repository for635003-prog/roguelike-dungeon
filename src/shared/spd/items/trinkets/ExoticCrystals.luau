-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/ExoticCrystals.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local ExoticCrystals = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ExoticCrystals", Trinket)

function ExoticCrystals:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.EXOTIC_CRYSTALS or 0
end

function ExoticCrystals:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function ExoticCrystals:statsDesc(): string
	local Messages = J.Messages
	local lvl = if self:isIdentified() then self:buffedLvl() else 0
	return Messages.get(
		self,
		if self:isIdentified() then "stats_desc" else "typical_stats_desc",
		Messages.decimalFormat("#.##", f32(100 * ExoticCrystals.consumableExoticChance(lvl))),
		Messages.decimalFormat("#.##", f32(100 * ExoticCrystals.extraConsumableChance(lvl)))
	)
end

function ExoticCrystals.consumableExoticChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ExoticCrystals)
	end
	if level == -1 then
		return 0
	else
		return f32(f32(0.2) + f32(f32(0.2) * (level :: number)))
	end
end

function ExoticCrystals.extraConsumableChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ExoticCrystals)
	end
	if level == -1 then
		return 0
	else
		return f32((level :: number) / 3) --0/33/67/100&
	end
end

return ExoticCrystals
