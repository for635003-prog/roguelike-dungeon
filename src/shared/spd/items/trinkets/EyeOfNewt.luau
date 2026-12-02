-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/EyeOfNewt.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local EyeOfNewt = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.EyeOfNewt", Trinket)

function EyeOfNewt:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.EYE_OF_NEWT or 0
end

function EyeOfNewt:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function EyeOfNewt:statsDesc(): string
	local Messages = J.Messages
	local lvl = if self:isIdentified() then self:buffedLvl() else 0
	return Messages.get(
		self,
		if self:isIdentified() then "stats_desc" else "typical_stats_desc",
		Messages.decimalFormat("#.##", f32(100 * f32(1 - EyeOfNewt.visionRangeMultiplier(lvl)))),
		EyeOfNewt.mindVisionRange(lvl)
	)
end

function EyeOfNewt.visionRangeMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(EyeOfNewt)
	end
	if (level :: number) < 0 then
		return 1
	else
		return f32(f32(0.875) - f32(f32(0.125) * (level :: number)))
	end
end

function EyeOfNewt.mindVisionRange(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(EyeOfNewt)
	end
	if (level :: number) < 0 then
		return 0
	else
		return 2 + (level :: number)
	end
end

return EyeOfNewt
