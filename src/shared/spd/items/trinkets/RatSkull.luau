-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/RatSkull.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- exoticChanceMultiplier() and exoticChanceMultiplier(level) are one function: no level is the
-- held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trinket = J.Trinket
local RatSkull = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.RatSkull", Trinket)

function RatSkull:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.RAT_SKULL or 0
end

function RatSkull:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function RatSkull:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(self, "stats_desc", Jm.toInt(RatSkull.exoticChanceMultiplier(self:buffedLvl())))
	else
		return Messages.get(self, "typical_stats_desc", Jm.toInt(RatSkull.exoticChanceMultiplier(0)))
	end
end

function RatSkull.exoticChanceMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(RatSkull)
	end
	if level == -1 then
		return 1
	else
		return 2 + 1 * (level :: number)
	end
end

return RatSkull
