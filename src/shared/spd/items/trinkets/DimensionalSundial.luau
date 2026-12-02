-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/DimensionalSundial.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The two enemySpawnMultiplier overloads are one function each: no level is the held trinket's.
-- GregorianCalendar's HOUR_OF_DAY is the device's local hour, os.date("*t").hour.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trinket = J.Trinket
local DimensionalSundial =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.DimensionalSundial", Trinket)

function DimensionalSundial:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.SUNDIAL or 0
end

function DimensionalSundial:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function DimensionalSundial:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Jm.toInt(f32(100 * f32(1 - DimensionalSundial.enemySpawnMultiplierDaytime(self:buffedLvl())))),
			Jm.toInt(f32(100 * f32(DimensionalSundial.enemySpawnMultiplierNighttime(self:buffedLvl()) - 1)))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Jm.toInt(f32(100 * f32(1 - DimensionalSundial.enemySpawnMultiplierDaytime(0)))),
			Jm.toInt(f32(100 * f32(DimensionalSundial.enemySpawnMultiplierNighttime(0) - 1)))
		)
	end
end

DimensionalSundial.sundialWarned = false

-- the local hour of the day, 0-23 (Calendar.HOUR_OF_DAY); a spec may replace it
function DimensionalSundial.hourOfDay(): number
	return (os.date("*t") :: any).hour
end

function DimensionalSundial.spawnMultiplierAtCurrentTime(): number
	if Trinket.trinketLevel(DimensionalSundial) ~= -1 then
		local hour = DimensionalSundial.hourOfDay()
		if hour >= 20 or hour <= 7 then
			if not DimensionalSundial.sundialWarned then
				J.GLog.w(J.Messages.get(DimensionalSundial, "warning"))
				DimensionalSundial.sundialWarned = true
			end
			return DimensionalSundial.enemySpawnMultiplierNighttime()
		else
			return DimensionalSundial.enemySpawnMultiplierDaytime()
		end
	else
		return 1
	end
end

function DimensionalSundial.enemySpawnMultiplierDaytime(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(DimensionalSundial)
	end
	if level == -1 then
		return 1
	else
		return f32(f32(0.95) - f32(f32(0.05) * (level :: number)))
	end
end

function DimensionalSundial.enemySpawnMultiplierNighttime(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(DimensionalSundial)
	end
	if level == -1 then
		return 1
	else
		return f32(f32(1.25) + f32(f32(0.25) * (level :: number)))
	end
end

return DimensionalSundial
