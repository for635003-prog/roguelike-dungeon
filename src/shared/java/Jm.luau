--!native
-- Java number and string semantics for ported code (docs/PORTING.md §5, §6): casts that truncate,
-- Math.round that rounds half up, truncating integer division, float32 rounding, 32-bit wrapping,
-- String.hashCode and String.format.

local FloatToString = require(script.Parent.FloatToString)

local Jm = {}

local floor, abs = math.floor, math.abs
local TWO31, TWO32 = 2147483648, 4294967296

Jm.INT_MAX = 2147483647
Jm.INT_MIN = -2147483648
Jm.LONG_MAX = 9.223372036854776e18 -- 2^63 - 1 is not exact as a double; for comparisons only
Jm.FLOAT_MAX = 3.4028234663852886e38
Jm.FLOAT_MIN = 1.401298464324817e-45

-- (int) x: toward zero, NaN to 0, clamped to the int range.
function Jm.toInt(x: number): number
	if x ~= x then
		return 0
	elseif x >= TWO31 then
		return TWO31 - 1
	elseif x <= -TWO31 then
		return -TWO31
	end
	-- `+ 0` turns -0 (from -floor(0.5)) into 0: Java's ints have no -0
	return (if x >= 0 then floor(x) else -floor(-x)) + 0
end

-- Math.round(x): floor(x + 0.5), so -2.5 rounds to -2.
function Jm.round(x: number): number
	if x ~= x then
		return 0
	end
	return floor(x + 0.5)
end

-- Integer a / b, truncating toward zero.
function Jm.idiv(a: number, b: number): number
	if b == 0 then
		error("ArithmeticException: / by zero", 2)
	end
	local q = a / b
	-- `+ 0` turns the -0 that -floor(-0.5) gives into 0, as Java's ints have no -0
	return (if q >= 0 then floor(q) else -floor(-q)) + 0
end

-- Integer a % b with the sign of a.
Jm.imod = math.fmod

-- The nearest float32, as Java float arithmetic rounds each result.
local f32buf = buffer.create(4)
function Jm.f32(x: number): number
	buffer.writef32(f32buf, 0, x)
	return buffer.readf32(f32buf, 0)
end

-- Wraps a whole number to a signed 32-bit int, as Java int arithmetic overflows.
function Jm.i32(x: number): number
	x = x % TWO32
	return if x >= TWO31 then x - TWO32 else x
end

function Jm.signum(x: number): number
	return if x > 0 then 1 elseif x < 0 then -1 else 0
end

-- Java's ternary-free clamps used all over the original.
function Jm.gate(min: number, value: number, max: number): number
	if value < min then
		return min
	elseif value > max then
		return max
	end
	return value
end

-- String.hashCode over UTF-16 code units.
function Jm.hashString(s: string): number
	local h = 0
	for _, c in utf8.codes(s) do
		if c >= 0x10000 then
			c -= 0x10000
			h = (h * 31 + (0xD800 + floor(c / 1024))) % TWO32
			h = (h * 31 + (0xDC00 + c % 1024)) % TWO32
		else
			h = (h * 31 + c) % TWO32
		end
	end
	return if h >= TWO31 then h - TWO32 else h
end

-- Float.toString / "" + f for a float, as JDK 17 prints it (FloatToString.luau): plain from 10^-3
-- up to 10^7, E notation outside (5.222559E-4, 1.0E7).
function Jm.fstr(x: number): string
	local f = Jm.f32(x)
	if f == floor(f) and f ~= 0 and abs(f) < 1e7 then
		return string.format("%d.0", f)
	end
	return FloatToString.float(f)
end

-- Double.toString / "" + d for a double, as JDK 17 prints it.
function Jm.dstr(x: number): string
	if x == floor(x) and x ~= 0 and abs(x) < 1e7 then
		return string.format("%d.0", x)
	end
	return FloatToString.double(x)
end

-- "" + v as Java would print it: ints without a fraction, other numbers as floats (Jm.fstr; a
-- double the caller knows is one goes through Jm.dstr), booleans and nil as words, objects through
-- their toString.
function Jm.str(v: any): string
	local t = type(v)
	if t == "number" then
		if v == floor(v) and abs(v) < 2 ^ 53 then
			return string.format("%d", v)
		end
		return Jm.fstr(v)
	elseif t == "string" then
		return v
	elseif t == "nil" then
		return "null"
	elseif t == "table" and v.toString then
		return v:toString()
	end
	return tostring(v)
end

-- %.{prec}f as Java's Formatter does it: the shortest decimal that reads back as the double
-- (Double.toString's digits), rounded HALF_UP, so 1.005 gives "1.01" where C gives "1.00".
local function fixed(x: number, prec: number): string
	if x ~= x then
		return "NaN"
	elseif x == math.huge or x == -math.huge then
		return if x > 0 then "Infinity" else "-Infinity"
	end
	local neg = x < 0
	local a = abs(x)
	local digits, exp = "0", 0
	if a ~= 0 then
		for d = 1, 17 do
			local s = string.format("%." .. (d - 1) .. "e", a)
			if tonumber(s) == a or d == 17 then
				local mant, e = string.match(s, "^([%d%.]+)e([-+]%d+)$")
				digits = string.gsub(mant :: string, "%.", "")
				exp = tonumber(e) :: number
				break
			end
		end
	end
	-- the value is 0.<digits> * 10^(exp + 1); keep exp + 1 + prec digits
	local keep = exp + 1 + prec
	local list = {}
	for i = 1, #digits do
		list[i] = string.byte(digits, i) - 48
	end
	if keep < 0 then
		list, exp, keep = { 0 }, -prec - 1, 0
	elseif keep < #list then
		local up = list[keep + 1] >= 5
		for i = #list, keep + 1, -1 do
			list[i] = nil
		end
		if up then
			local i = keep
			while i >= 1 do
				if list[i] == 9 then
					list[i] = 0
					i -= 1
				else
					list[i] += 1
					break
				end
			end
			if i == 0 then
				table.insert(list, 1, 1)
				exp += 1
			end
		end
	end
	-- lay out the digits around the point
	local intDigits = exp + 1
	local int, frac = {}, {}
	for i = 1, math.max(intDigits, 1) do
		int[i] = if i <= intDigits then (list[i] or 0) else 0
	end
	for i = 1, prec do
		local idx = intDigits + i
		frac[i] = if idx >= 1 then (list[idx] or 0) else 0
	end
	local intStr = if intDigits <= 0 then "0" else table.concat(int)
	local s = intStr .. (if prec > 0 then "." .. table.concat(frac) else "")
	if neg then
		s = "-" .. s
	end
	return s
end

local function group(digits: string): string
	local int, rest = string.match(digits, "^(%d+)(.*)$")
	if not int then
		return digits
	end
	local out = string.reverse((string.gsub(string.reverse(int), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return out .. rest
end

-- String.format(fmt, ...) for the conversions the original uses: %s %d %f %x %X %c %b %e %% %n,
-- with argument indices (%1$s), flags (- 0 + , space), width and precision.
function Jm.format(fmt: string, ...: any): string
	local args = table.pack(...)
	local nextArg = 0
	return (
		string.gsub(
			fmt,
			"%%([%d%$%-+, #%.]*)([sdfxXcbBe%%n])",
			(
					function(spec: string, conv: string): string
						local idx, flags, width, prec = "", "", "", ""
						local i, rest = string.match(spec, "^(%d+%$)(.*)$")
						if i then
							idx, spec = i, rest
						end
						local f, r1 = string.match(spec, "^([-+, #0]*)(.*)$")
						flags, spec = f or "", r1 or ""
						local wd, r2 = string.match(spec, "^(%d*)(.*)$")
						width, spec = wd or "", r2 or ""
						prec = string.match(spec, "^%.(%d+)") or ""
						if conv == "%" then
							return "%"
						elseif conv == "n" then
							return "\n"
						end
						local v
						if idx ~= "" then
							v = args[tonumber(string.sub(idx, 1, -2)) :: number]
						else
							nextArg += 1
							v = args[nextArg]
						end
						local s
						if conv == "s" then
							s = Jm.str(v)
							if prec ~= "" then
								s = string.sub(s, 1, tonumber(prec) :: number)
							end
						elseif conv == "d" and v == nil then
							s = "null"
						elseif conv == "d" then
							s = string.format("%d", if type(v) == "number" then v else tonumber(v) or 0)
							if string.find(flags, ",", 1, true) then
								local neg = string.sub(s, 1, 1) == "-"
								s = group(if neg then string.sub(s, 2) else s)
								if neg then
									s = "-" .. s
								end
							end
						elseif conv == "f" then
							s = fixed(v, if prec ~= "" then tonumber(prec) :: number else 6)
							if string.find(flags, ",", 1, true) then
								local neg = string.sub(s, 1, 1) == "-"
								s = group(if neg then string.sub(s, 2) else s)
								if neg then
									s = "-" .. s
								end
							end
						elseif conv == "e" then
							s = string.format("%." .. (if prec ~= "" then prec else "6") .. "e", v)
						elseif conv == "x" or conv == "X" then
							local n = v
							if n < 0 then
								n += TWO32
							end
							s = string.format(if conv == "x" then "%x" else "%X", n)
						elseif conv == "c" then
							s = if type(v) == "number" then utf8.char(v) else tostring(v)
						else -- b, B
							s = if v == nil or v == false then "false" else "true"
							if conv == "B" then
								s = string.upper(s)
							end
						end
						if (conv == "d" or conv == "f") and type(v) == "number" and v >= 0 then
							if string.find(flags, "+", 1, true) then
								s = "+" .. s
							elseif string.find(flags, " ", 1, true) then
								s = " " .. s
							end
						end
						local w = tonumber(width)
						if w and #s < w then
							if string.find(flags, "-", 1, true) then
								s ..= string.rep(" ", w - #s)
							elseif string.find(flags, "0", 1, true) and conv ~= "s" then
								local sign = string.match(s, "^[-+ ]") or ""
								s = sign .. string.rep("0", w - #s) .. string.sub(s, #sign + 1)
							else
								s = string.rep(" ", w - #s) .. s
							end
						end
						return s
					end
				) :: any
		)
	)
end

-- ---- Java exceptions (docs/PORTING.md section 7) ----

-- throw new IOException(msg): an error whose text starts with the exception's class name
function Jm.throw(exceptionClass: string, message: string?)
	error(exceptionClass .. (if message then ": " .. message else ""), 2)
end

-- Whether an error caught by pcall is a Java exception of one of these classes. Java's catch
-- also takes subclasses: pass every name the catch covers. With no names (catch Exception) it
-- takes anything.
function Jm.catches(err: any, ...: string): boolean
	if select("#", ...) == 0 then
		return true
	end
	local text = tostring(err)
	-- pcall prefixes "file:line: " to errors raised with a level
	local name = string.match(text, "([%a_][%w_]*Exception)") or string.match(text, "([%a_][%w_]*Error)")
	for i = 1, select("#", ...) do
		if name == (select(i, ...)) then
			return true
		end
	end
	return false
end

return Jm
