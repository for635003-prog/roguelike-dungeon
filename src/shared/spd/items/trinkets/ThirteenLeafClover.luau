-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/ThirteenLeafClover.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- alterHeroDamageChance() and alterHeroDamageChance(level) are one function: no level is the held
-- trinket's. The private static MAX_CHANCE is a module local.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trinket = J.Trinket
local ThirteenLeafClover =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.ThirteenLeafClover", Trinket)

local MAX_CHANCE = f32(0.6)

function ThirteenLeafClover:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.CLOVER or 0
end

function ThirteenLeafClover:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function ThirteenLeafClover:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		local chance = ThirteenLeafClover.alterHeroDamageChance(self:buffedLvl())
		return Messages.get(
			self,
			"stats_desc",
			Jm.round(f32(f32(MAX_CHANCE * 100) * chance)),
			Jm.round(f32(f32(f32(1 - MAX_CHANCE) * 100) * chance))
		)
	else
		local chance = ThirteenLeafClover.alterHeroDamageChance(0)
		return Messages.get(
			self,
			"typical_stats_desc",
			Jm.round(f32(f32(MAX_CHANCE * 100) * chance)),
			Jm.round(f32(f32(f32(1 - MAX_CHANCE) * 100) * chance))
		)
	end
end

function ThirteenLeafClover.alterHeroDamageChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(ThirteenLeafClover)
	end
	if (level :: number) <= -1 then
		return 0
	else
		return f32(f32(0.25) + f32(f32(0.25) * (level :: number)))
	end
end

function ThirteenLeafClover.alterDamageRoll(min: number, max: number): number
	if J.Random.Float() < MAX_CHANCE then
		return max
	else
		return min
	end
end

return ThirteenLeafClover
