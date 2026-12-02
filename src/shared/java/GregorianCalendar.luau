-- java.util.GregorianCalendar and the java.util.Calendar constants the original uses
-- (docs/PORTING.md §4): utils/Holiday and SurfaceScene read one. A calendar here is a date in the
-- proleptic Gregorian calendar (Java switches to the Julian one before 15 October 1582, a date no
-- game reaches) with the fields Holiday and SurfaceScene ask for: get(YEAR), get(MONTH) (0-based,
-- JANUARY = 0), get(DAY_OF_MONTH), get(DAY_OF_YEAR) (1-based), get(HOUR_OF_DAY) (0 to 23; midnight
-- for a calendar made from a date) and getActualMaximum(DAY_OF_YEAR) (365 or 366).
--
-- getInstance() is the device's local date now, as Java's default time zone gives it: os.date on
-- the clock GregorianCalendar.now() reads (os.time()). Specs set `now` to a fixed time so nothing
-- depends on the day they run (tests/run.luau), as the unseeded generators are set (§8).

local GregorianCalendar = {}
GregorianCalendar.__index = GregorianCalendar

-- java.util.Calendar's field numbers and months
GregorianCalendar.YEAR = 1
GregorianCalendar.MONTH = 2
GregorianCalendar.DAY_OF_MONTH = 5
GregorianCalendar.DAY_OF_YEAR = 6
GregorianCalendar.HOUR_OF_DAY = 11

GregorianCalendar.JANUARY = 0
GregorianCalendar.FEBRUARY = 1
GregorianCalendar.MARCH = 2
GregorianCalendar.APRIL = 3
GregorianCalendar.MAY = 4
GregorianCalendar.JUNE = 5
GregorianCalendar.JULY = 6
GregorianCalendar.AUGUST = 7
GregorianCalendar.SEPTEMBER = 8
GregorianCalendar.OCTOBER = 9
GregorianCalendar.NOVEMBER = 10
GregorianCalendar.DECEMBER = 11

local DAYS_BEFORE = { 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334 }

local function isLeapYear(year: number): boolean
	return (year % 4 == 0 and year % 100 ~= 0) or year % 400 == 0
end

-- new GregorianCalendar(year, month, dayOfMonth): month 0-based, as Java's
function GregorianCalendar.new(year: number, month: number, dayOfMonth: number): any
	assert(month >= 0 and month <= 11, "GregorianCalendar: month out of range")
	local self = setmetatable({}, GregorianCalendar)
	self._year = year
	self._month = month
	self._day = dayOfMonth
	self._dayOfYear = DAYS_BEFORE[month + 1] + dayOfMonth + (if month > 1 and isLeapYear(year) then 1 else 0)
	self._hour = 0
	return self
end

-- the clock getInstance reads: seconds since the epoch
function GregorianCalendar.now(): number
	return os.time()
end

-- Calendar.getInstance(): the local date now
function GregorianCalendar.getInstance(): any
	local t = os.date("*t", GregorianCalendar.now()) :: any
	local cal = GregorianCalendar.new(t.year, t.month - 1, t.day)
	cal._hour = t.hour
	return cal
end

function GregorianCalendar:get(field: number): number
	if field == GregorianCalendar.YEAR then
		return self._year
	elseif field == GregorianCalendar.MONTH then
		return self._month
	elseif field == GregorianCalendar.DAY_OF_MONTH then
		return self._day
	elseif field == GregorianCalendar.DAY_OF_YEAR then
		return self._dayOfYear
	elseif field == GregorianCalendar.HOUR_OF_DAY then
		return self._hour
	end
	error("GregorianCalendar: field " .. tostring(field) .. " is not emulated")
end

function GregorianCalendar:getActualMaximum(field: number): number
	if field == GregorianCalendar.DAY_OF_YEAR then
		return if isLeapYear(self._year) then 366 else 365
	end
	error("GregorianCalendar: field " .. tostring(field) .. " is not emulated")
end

return GregorianCalendar
