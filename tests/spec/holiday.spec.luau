-- utils/Holiday gives the original's holidays (issue #131): every line of tests/fixtures/holiday.txt,
-- printed by tools/oracle/HolidayOracle.java from the original's class compiled unchanged, is
-- rebuilt here by the same calls on the port and compared:
-- - getHolidayForDate for every day of 1990 to 2110, as runs of days with the same holiday (the
--   dates come from java/GregorianCalendar.luau, the port's calendar);
-- - isLunarNewYear's days for 1990 to 2110 (the hard-coded years 2020 to 2100 and the default);
-- - isEaster's days for 1583 to 2400, with and without a leap day;
-- - getCurrentHoliday through the cache, and clearCachedHoliday.
-- The spec runner pins the device clock to a day with no holiday (tests/run.luau); the last case
-- moves it and checks that getCurrentHoliday reads it once and keeps it until the cache is cleared.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local want: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/holiday.txt"), "[^\r\n]+") do
	table.insert(want, line)
end

local function compare(kind: string, got: { string })
	local i = 0
	for _, line in want do
		if string.sub(line, 1, #kind + 1) == kind .. " " then
			i += 1
			check(got[i] == line, kind .. " line " .. i .. ":\n got  " .. tostring(got[i]) .. "\n want " .. line)
		end
	end
	check(i > 0, "no " .. kind .. " lines in the fixture")
	check(#got == i, kind .. ": " .. #got .. " lines, the fixture has " .. i)
end

local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function range(y: number, test: (number) -> boolean): string
	local from, to = -1, -1
	for d = 1, 366 do
		if test(d) then
			if from == -1 then
				from = d
			end
			check(from == d or to == d - 1, "two runs in " .. y)
			to = d
		end
	end
	return if from == -1 then " -" else " " .. from .. " " .. to
end

return {
	["getHolidayForDate matches the original on every day of 1990 to 2110"] = function()
		local Holiday, Calendar = J.Holiday, J.GregorianCalendar
		local got = {}
		for y = 1990, 2110 do
			local leap = Calendar.new(y, 0, 1):getActualMaximum(Calendar.DAY_OF_YEAR) == 366
			local run, rm, rd, n = nil, 0, 0, 0
			for m = 0, 11 do
				local days = MONTH_DAYS[m + 1] + (if m == 1 and leap then 1 else 0)
				for d = 1, days do
					local h = Holiday.getHolidayForDate(Calendar.new(y, m, d))
					if h ~= run then
						if run ~= nil then
							table.insert(got, `H {y} {rm} {rd} {n} {run:name()}`)
						end
						run, rm, rd, n = h, m, d, 0
					end
					n += 1
				end
			end
			table.insert(got, `H {y} {rm} {rd} {n} {run:name()}`)
		end
		compare("H", got)
	end,

	["isLunarNewYear and isEaster match the original"] = function()
		local Holiday = J.Holiday
		local lunar = {}
		for y = 1990, 2110 do
			table.insert(lunar, "L " .. y .. range(y, function(d)
				return Holiday.isLunarNewYear(y, d)
			end))
		end
		compare("L", lunar)
		local easter = {}
		for y = 1583, 2400 do
			for _, leap in { false, true } do
				table.insert(easter, "E " .. y .. " " .. tostring(leap) .. range(y, function(d)
					return Holiday.isEaster(y, d, leap)
				end))
			end
		end
		compare("E", easter)
	end,

	["getCurrentHoliday keeps the cached holiday until it is cleared"] = function()
		local Holiday, Calendar = J.Holiday, J.GregorianCalendar
		local got = {}
		for _, h in Holiday.values() do
			Holiday.cached = h
			table.insert(got, "C " .. Holiday.getCurrentHoliday():name())
		end
		Holiday.clearCachedHoliday()
		table.insert(got, "C cleared " .. (if Holiday.cached == nil then "null" else Holiday.cached:name()))
		compare("C", got)

		-- the device's day, read once: the runner's pinned day has no holiday
		check(Holiday.getCurrentHoliday() == Holiday.NONE, "the pinned day is not NONE")
		local now = Calendar.now
		Calendar.now = function(): number
			return 1796126400 -- 2026-12-01 12:00 UTC: Pixel Dungeon's birthday
		end
		check(Holiday.getCurrentHoliday() == Holiday.NONE, "the cache was read again")
		Holiday.clearCachedHoliday()
		check(Holiday.getCurrentHoliday() == Holiday.PD_BIRTHDAY, "the new day was not read")
		Calendar.now = now
		Holiday.clearCachedHoliday()
		check(Holiday.getCurrentHoliday() == Holiday.NONE, "the pinned day came back")
	end,
}
