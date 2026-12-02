-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/PetrifiedSeed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local PetrifiedSeed = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.PetrifiedSeed", Trinket)

function PetrifiedSeed:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.PETRIFIED_SEED or 0
end

function PetrifiedSeed:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function PetrifiedSeed:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Messages.decimalFormat("#.##", f32(100 * PetrifiedSeed.stoneInsteadOfSeedChance(self:buffedLvl()))),
			Messages.decimalFormat("#.##", f32(100 * f32(PetrifiedSeed.grassLootMultiplier(self:buffedLvl()) - 1)))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Messages.decimalFormat("#.##", f32(100 * PetrifiedSeed.stoneInsteadOfSeedChance(0))),
			Messages.decimalFormat("#.##", f32(100 * f32(PetrifiedSeed.grassLootMultiplier(0) - 1)))
		)
	end
end

function PetrifiedSeed.grassLootMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(PetrifiedSeed)
	end
	if (level :: number) <= 0 then
		return 1
	else
		return f32(1 + f32(f32(f32(0.25) * (level :: number)) / 3))
	end
end

--when accounting for boosts, we effectively get:
--stones: 25/50/75/100%
--seeds:  75/58/38/25%
function PetrifiedSeed.stoneInsteadOfSeedChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(PetrifiedSeed)
	end
	if level == 0 then
		return f32(0.25)
	elseif level == 1 then
		return f32(0.46)
	elseif level == 2 then
		return f32(0.65)
	elseif level == 3 then
		return f32(0.8)
	else
		return 0
	end
end

return PetrifiedSeed
