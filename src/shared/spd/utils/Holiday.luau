-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/utils/Holiday.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The calendar is java/GregorianCalendar.luau (J.GregorianCalendar): getInstance() is the device's
-- local date. The private static `cached` is the field `Holiday.cached`, which specs set as the
-- oracles set it by reflection.

local J = require(script.Parent.Parent.Parent.J)

local Holiday = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.utils.Holiday", {
	"NONE",

	"LUNAR_NEW_YEAR", --Varies, sometime in late Jan to Late Feb              (7 days)
	"APRIL_FOOLS", --April 1st, can override easter                        (1 day)
	"EASTER", --Varies, sometime in Late Mar to Late Apr              (6-7 days)
	--Nothing in May
	"PRIDE", --Jun 24th to Jun 30th                                  (7 days)
	--Nothing in Jul
	"SHATTEREDPD_BIRTHDAY", --Aug 1st to Aug 7th                                    (7 days)
	--Nothing in Sept
	"HALLOWEEN", --Oct 24th to Oct 31st                                  (7 days)
	--Nothing in Nov
	"PD_BIRTHDAY", --Dec 1st to Dec 7th                                    (7 days)
	"WINTER_HOLIDAYS", --Dec 15th to Dec 26th                                  (12 days)
	"NEW_YEARS", --Dec 27th to Jan 2nd                                   (7 days)
})

--total of 61-62 festive days each year, mainly concentrated in Late Oct to Early Feb

--we cache the holiday here so that holiday logic doesn't suddenly shut off mid-game
--this gets cleared on game launch (of course), and whenever leaving a game scene
Holiday.cached = nil :: any
function Holiday.clearCachedHoliday()
	Holiday.cached = nil
end

function Holiday.getCurrentHoliday(): any
	if Holiday.cached == nil then
		Holiday.cached = Holiday.getHolidayForDate(J.GregorianCalendar.getInstance())
	end
	return Holiday.cached
end

--requires a gregorian calendar
function Holiday.getHolidayForDate(cal: any): any
	local Calendar = J.GregorianCalendar

	--Lunar New Year
	if Holiday.isLunarNewYear(cal:get(Calendar.YEAR), cal:get(Calendar.DAY_OF_YEAR)) then
		return Holiday.LUNAR_NEW_YEAR
	end

	--April Fools
	if cal:get(Calendar.MONTH) == Calendar.APRIL and cal:get(Calendar.DAY_OF_MONTH) == 1 then
		return Holiday.APRIL_FOOLS
	end

	--Easter
	if
		Holiday.isEaster(
			cal:get(Calendar.YEAR),
			cal:get(Calendar.DAY_OF_YEAR),
			cal:getActualMaximum(Calendar.DAY_OF_YEAR) == 366
		)
	then
		return Holiday.EASTER
	end

	--Pride
	if cal:get(Calendar.MONTH) == Calendar.JUNE and cal:get(Calendar.DAY_OF_MONTH) >= 24 then
		return Holiday.PRIDE
	end

	--Shattered's Birthday
	if cal:get(Calendar.MONTH) == Calendar.AUGUST and cal:get(Calendar.DAY_OF_MONTH) <= 7 then
		return Holiday.SHATTEREDPD_BIRTHDAY
	end

	--Halloween
	if cal:get(Calendar.MONTH) == Calendar.OCTOBER and cal:get(Calendar.DAY_OF_MONTH) >= 24 then
		return Holiday.HALLOWEEN
	end

	--Pixel Dungeon's Birthday
	if cal:get(Calendar.MONTH) == Calendar.DECEMBER and cal:get(Calendar.DAY_OF_MONTH) <= 7 then
		return Holiday.PD_BIRTHDAY
	end

	--Winter Holidays
	if
		cal:get(Calendar.MONTH) == Calendar.DECEMBER
		and cal:get(Calendar.DAY_OF_MONTH) >= 15
		and cal:get(Calendar.DAY_OF_MONTH) <= 26
	then
		return Holiday.WINTER_HOLIDAYS
	end

	--New Years
	if
		(cal:get(Calendar.MONTH) == Calendar.DECEMBER and cal:get(Calendar.DAY_OF_MONTH) >= 27)
		or (cal:get(Calendar.MONTH) == Calendar.JANUARY and cal:get(Calendar.DAY_OF_MONTH) <= 2)
	then
		return Holiday.NEW_YEARS
	end

	return Holiday.NONE
end

--has to be hard-coded on a per-year basis =S
--yes, I really did hardcode this all the way from 2020 to 2100
local LUNAR_NEW_YEAR_DAY: { [number]: number } = {
	[2020] = 25, --January 25th
	[2021] = 31 + 12, --February 12th
	[2022] = 31 + 1, --February 1st
	[2023] = 22, --January 22nd
	[2024] = 31 + 10, --February 10th
	[2025] = 29, --January 29th
	[2026] = 31 + 17, --February 17th
	[2027] = 31 + 6, --February 6th
	[2028] = 26, --January 26th
	[2029] = 31 + 13, --February 13th
	[2030] = 31 + 3, --February 3rd
	[2031] = 23, --January 23rd
	[2032] = 31 + 11, --February 11th
	[2033] = 31, --January 31st
	[2034] = 31 + 19, --February 19th
	[2035] = 31 + 8, --February 8th
	[2036] = 28, --January 28th
	[2037] = 31 + 15, --February 15th
	[2038] = 31 + 4, --February 4th
	[2039] = 24, --January 24th
	[2040] = 31 + 12, --February 12th
	[2041] = 31 + 1, --February 1st
	[2042] = 22, --January 22nd
	[2043] = 31 + 10, --February 10th
	[2044] = 30, --January 30th
	[2045] = 31 + 17, --February 17th
	[2046] = 31 + 6, --February 6th
	[2047] = 26, --January 26th
	[2048] = 31 + 14, --February 14th
	[2049] = 31 + 2, --February 2nd
	[2050] = 23, --January 23rd
	[2051] = 31 + 11, --February 11th
	[2052] = 31 + 1, --February 1st
	[2053] = 31 + 19, --February 19th
	[2054] = 31 + 8, --February 8th
	[2055] = 28, --January 28th
	[2056] = 31 + 15, --February 15th
	[2057] = 31 + 4, --February 4th
	[2058] = 24, --January 24th
	[2059] = 31 + 12, --February 12th
	[2060] = 31 + 2, --February 2nd
	[2061] = 21, --January 21st
	[2062] = 31 + 9, --February 9th
	[2063] = 29, --January 29th
	[2064] = 31 + 17, --February 17th
	[2065] = 31 + 5, --February 5th
	[2066] = 26, --January 26th
	[2067] = 31 + 14, --February 14th
	[2068] = 31 + 3, --February 3rd
	[2069] = 23, --January 23rd
	[2070] = 31 + 11, --February 11th
	[2071] = 31, --January 31st
	[2072] = 31 + 19, --February 19th
	[2073] = 31 + 7, --February 7th
	[2074] = 27, --January 27th
	[2075] = 31 + 15, --February 15th
	[2076] = 31 + 5, --February 5th
	[2077] = 24, --January 24th
	[2078] = 31 + 12, --February 12th
	[2079] = 31 + 2, --February 2nd
	[2080] = 22, --January 22nd
	[2081] = 31 + 9, --February 9th
	[2082] = 29, --January 29th
	[2083] = 31 + 17, --February 17th
	[2084] = 31 + 6, --February 6th
	[2085] = 26, --January 26th
	[2086] = 31 + 14, --February 14th
	[2087] = 31 + 3, --February 3rd
	[2088] = 24, --January 24th
	[2089] = 31 + 10, --February 10th
	[2090] = 30, --January 30th
	[2091] = 31 + 18, --February 18th
	[2092] = 31 + 7, --February 7th
	[2093] = 27, --January 27th
	[2094] = 31 + 15, --February 15th
	[2095] = 31 + 5, --February 5th
	[2096] = 25, --January 25th
	[2097] = 31 + 12, --February 12th
	[2098] = 31 + 1, --February 1st
	[2099] = 21, --January 21st
	[2100] = 31 + 9, --February 9th
}

function Holiday.isLunarNewYear(year: number, dayOfYear: number): boolean
	--defaults to February 5th
	local lunarNewYearDayOfYear = LUNAR_NEW_YEAR_DAY[year] or 31 + 5

	--celebrate for 7 days total, with Lunar New Year on the 5th day
	return dayOfYear >= lunarNewYearDayOfYear - 4 and dayOfYear <= lunarNewYearDayOfYear + 2
end

--has to be algorithmically computed =S
function Holiday.isEaster(year: number, dayOfYear: number, isLeapYear: boolean): boolean
	--if we're not in March or April, just skip out of all these calculations
	if dayOfYear < 59 or dayOfYear > 121 then
		return false
	end

	--Uses the Anonymous Gregorian Algorithm (every operand is non-negative for a year after 0)
	local a = year % 19
	local b = year // 100
	local c = year % 100
	local d = b // 4
	local e = b % 4
	local f = (b + 8) // 25
	local g = (b - f + 1) // 3
	local h = (a * 19 + b - d - g + 15) % 30
	local i = c // 4
	local k = c % 4
	local l = (32 + 2 * e + 2 * i - h - k) % 7
	local m = (a + h * 11 + l * 22) // 451
	local n = (h + l - m * 7 + 114) // 31
	local o = (h + l - m * 7 + 114) % 31

	local easterDayOfYear = 0

	if n == 3 then
		easterDayOfYear += 59 --march
	else
		easterDayOfYear += 90 --april
	end

	if isLeapYear then
		easterDayOfYear += 1 --add an extra day to account for February 29th
	end

	easterDayOfYear += (o + 1) --add day of month

	--celebrate for 7 days total, with Easter Sunday on the 5th day
	return dayOfYear >= easterDayOfYear - 4 and dayOfYear <= easterDayOfYear + 2
end

return Holiday
