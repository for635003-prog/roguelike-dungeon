-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/MimicTooth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local MimicTooth = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.MimicTooth", Trinket)

function MimicTooth:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.MIMIC_TOOTH or 0
end

function MimicTooth:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function MimicTooth:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Messages.decimalFormat("#.##", MimicTooth.mimicChanceMultiplier(self:buffedLvl())),
			Messages.decimalFormat("#.##", f32(100 * MimicTooth.ebonyMimicChance(self:buffedLvl())))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Messages.decimalFormat("#.##", MimicTooth.mimicChanceMultiplier(0)),
			Messages.decimalFormat("#.##", f32(100 * MimicTooth.ebonyMimicChance(0)))
		)
	end
end

function MimicTooth.mimicChanceMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(MimicTooth)
	end
	if level == -1 then
		return 1
	else
		return f32(f32(1.5) + f32(f32(0.5) * (level :: number)))
	end
end

function MimicTooth.stealthyMimics(): boolean
	return Trinket.trinketLevel(MimicTooth) >= 0
end

function MimicTooth.ebonyMimicChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(MimicTooth)
	end
	if (level :: number) >= 0 then
		return f32(f32(0.125) + f32(f32(0.125) * (level :: number)))
	else
		return 0
	end
end

return MimicTooth
