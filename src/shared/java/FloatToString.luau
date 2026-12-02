-- Float.toString and Double.toString as JDK 17 prints them (Jm.fstr, Jm.dstr; docs/PORTING.md
-- section 6), checked against tests/fixtures/float_string.txt (tools/oracle/FloatStringOracle.java).
--
-- JDK 17's text is not always the shortest decimal that reads back as the same value (JDK 19
-- changed that; 1.23456792E8f prints with one digit more than it needs, 2.0E-3 as "0.0020"). It
-- comes from these rules, which this module follows:
-- - A whole number that fits in a long and has no more than about 63 bits of span is printed from
--   its exact value; when it has more significant digits than the type carries, the extra low
--   digits are rounded away (half up).
-- - Otherwise digits are taken one at a time from the exact value d = B / S * 10^e: each digit is
--   B / S, B becomes 10 * (B mod S), and M (half an ulp, scaled like B, halved again for an exact
--   power of two) is multiplied by 10. It stops when the rest is below M ("low") or within M of
--   the next digit ("high"). That test is done on 32-bit ints when the values fit in about 31
--   bits, on longs when they fit in about 63, and exactly otherwise; the int and long versions
--   test "high" with > and let a growing M wrap around, the exact one tests it with >=.
-- - A value printed in E notation (exponent below -3 or 8 and up) never stops after its first
--   digit.
-- - The last digit is rounded up when only "high" holds, or both hold and the rest is over half a
--   digit, or exactly half with an odd last digit.
-- - Exponent 1 to 7: plain digits with at least one after the point; 0 down to -2: "0.00ddd";
--   anything else d.dddEn.

local FloatToString = {}

local BASE = 16777216 -- 2^24: one limb of an exact integer

-- ---- exact non-negative integers: little-endian arrays of 24-bit limbs, no leading zero limbs ----

local function big(n: number): { number }
	local t = {}
	while n > 0 do
		local r = n % BASE
		table.insert(t, r)
		n = (n - r) / BASE
	end
	return t
end

-- a * k, k a whole number up to 2^24
local function mulSmall(a: { number }, k: number): { number }
	local out, carry = table.create(#a + 1), 0
	for i = 1, #a do
		local v = a[i] * k + carry
		local r = v % BASE
		out[i] = r
		carry = (v - r) / BASE
	end
	while carry > 0 do
		local r = carry % BASE
		table.insert(out, r)
		carry = (carry - r) / BASE
	end
	return out
end

-- a * 5^p5 * 2^p2
local function mulPow52(a: { number }, p5: number, p2: number): { number }
	while p5 >= 10 do
		a = mulSmall(a, 9765625)
		p5 -= 10
	end
	if p5 > 0 then
		a = mulSmall(a, 5 ^ p5)
	end
	if #a == 0 then
		return a
	end
	local limbs = p2 // 24
	if limbs > 0 then
		local shifted = table.create(#a + limbs, 0)
		table.move(a, 1, #a, limbs + 1, shifted)
		a = shifted
	end
	local bits = p2 % 24
	if bits > 0 then
		a = mulSmall(a, 2 ^ bits)
	end
	return a
end

local function trim(a: { number }): { number }
	local n = #a
	while n > 0 and a[n] == 0 do
		a[n] = nil
		n -= 1
	end
	return a
end

local function cmp(a: { number }, b: { number }): number
	if #a ~= #b then
		return if #a < #b then -1 else 1
	end
	for i = #a, 1, -1 do
		if a[i] ~= b[i] then
			return if a[i] < b[i] then -1 else 1
		end
	end
	return 0
end

local function add(a: { number }, b: { number }): { number }
	local n = math.max(#a, #b)
	local out, carry = table.create(n + 1), 0
	for i = 1, n do
		local v = (a[i] or 0) + (b[i] or 0) + carry
		if v >= BASE then
			out[i], carry = v - BASE, 1
		else
			out[i], carry = v, 0
		end
	end
	if carry > 0 then
		out[n + 1] = carry
	end
	return out
end

-- a - b, a >= b
local function sub(a: { number }, b: { number }): { number }
	local out, borrow = table.create(#a), 0
	for i = 1, #a do
		local v = a[i] - (b[i] or 0) - borrow
		if v < 0 then
			out[i], borrow = v + BASE, 1
		else
			out[i], borrow = v, 0
		end
	end
	return trim(out)
end

-- 2^n
local function pow2(n: number): { number }
	return mulPow52({ 1 }, 0, n)
end

-- ---- Java's int (width 32) and long (width 64): two's complement held as the unsigned value ----

local TWO = { [32] = pow2(32), [64] = pow2(64) }
local HALF = { [32] = pow2(31), [64] = pow2(63) }

-- x mod 2^width, x >= 0
local function wrap(x: { number }, width: number): { number }
	local limbs, bits = width // 24, width % 24
	if #x <= limbs then
		return x
	end
	local out = table.move(x, 1, limbs, 1, table.create(limbs + 1))
	out[limbs + 1] = x[limbs + 1] % 2 ^ bits
	return trim(out)
end

local function negative(x: { number }, width: number): boolean
	return cmp(x, HALF[width]) >= 0
end

-- a < b as signed values of that width
local function less(a: { number }, b: { number }, width: number): boolean
	local na, nb = negative(a, width), negative(b, width)
	if na ~= nb then
		return na
	end
	return cmp(a, b) < 0
end

-- ---- the digits ----

local function bitLength(a: { number }): number
	if #a == 0 then
		return 0
	end
	local top, bits = a[#a], 0
	while top >= 1 do
		top //= 2
		bits += 1
	end
	return (#a - 1) * 24 + bits
end

-- the size estimates' bits of 5^i: exact for i up to 26, 3 per power beyond
local N5_BITS: { [number]: number } = {}
for i = 0, 26 do
	N5_BITS[i] = bitLength(mulPow52({ 1 }, i, 0))
end
local function n5Bits(i: number): number
	return if i < 27 then N5_BITS[i] else i * 3
end

-- how many low decimal digits of 2^p carry nothing: the digits of 2^p but one, for 1 < p < 64
local function insignificantDigits(p: number): number
	if p > 1 and p < 64 then
		return #string.format("%.0f", 2 ^ p) - 1
	end
	return 0
end

-- the decimal digits of an exact integer
local function decimal(a: { number }): string
	if #a == 0 then
		return "0"
	end
	local cur = table.clone(a)
	local parts = {}
	while #cur > 0 do
		local rem = 0
		for i = #cur, 1, -1 do
			local v = rem * BASE + cur[i]
			local q = v // 1e7
			rem = v - q * 1e7
			cur[i] = q
		end
		trim(cur)
		table.insert(parts, 1, rem)
	end
	local s = { tostring(parts[1]) }
	for i = 2, #parts do
		s[i] = string.format("%07d", parts[i])
	end
	return table.concat(s)
end

-- a decimal string plus one
local function increment(s: string): string
	local i = #s
	while i >= 1 and string.byte(s, i) == 57 do
		i -= 1
	end
	if i == 0 then
		return "1" .. string.rep("0", #s)
	end
	return string.sub(s, 1, i - 1) .. string.char(string.byte(s, i) + 1) .. string.rep("0", #s - i)
end

-- a whole number from its exact value: the digits, and where the point goes after the first
local function wholeDigits(value: { number }, insignificant: number): ({ number }, number)
	local text = decimal(value)
	if insignificant > 0 then
		local keep = #text - insignificant
		local up = string.byte(text, keep + 1) >= 53 -- the dropped part is half or more
		text = string.sub(text, 1, keep)
		if up then
			text = increment(text)
		end
	end
	local exponent = #text + insignificant
	text = string.gsub(text, "0+$", "")
	local digits = table.create(#text)
	for i = 1, #text do
		digits[i] = string.byte(text, i) - 48
	end
	return digits, exponent
end

-- floor(log10(d)) as the original's estimate gives it (sometimes one too high, never too low)
local function estimateExponent(fract: number, binExp: number): number
	local d2 = fract / 2 ^ 52
	local d = (d2 - 1.5) * 0.289529654 + 0.176091259 + binExp * 0.301029995663981
	return math.floor(d) + 0
end

-- The digits of the value fract * 2^(binExp - 52) (fract a whole number with bit 52 set) and the
-- decimal exponent of the point; nSignificant is how many bits the type holds for this value.
local function generate(binExp: number, fract: number, nSignificant: number): ({ number }, number)
	local odd, tailZeros = fract, 0
	while odd % 2 == 0 do
		odd /= 2
		tailZeros += 1
	end
	local nFractBits = 53 - tailZeros
	local nTinyBits = math.max(0, nFractBits - binExp - 1)

	-- a whole number of up to 63 bits: from its exact value
	if binExp <= 62 and binExp >= -21 and nTinyBits == 0 then
		local insignificant = if binExp > nSignificant then insignificantDigits(binExp - nSignificant - 1) else 0
		return wholeDigits(mulPow52(big(odd), 0, binExp - nFractBits + 1), insignificant)
	end

	-- d = B / S * 10^decExp, with M half an ulp scaled like B
	local decExp = estimateExponent(fract, binExp)
	local B5 = math.max(0, -decExp)
	local B2 = B5 + nTinyBits + binExp
	local S5 = math.max(0, decExp)
	local S2 = S5 + nTinyBits
	local M5 = B5
	local M2 = B2 - nSignificant
	B2 -= nFractBits - 1
	local common = math.min(B2, S2)
	B2 -= common
	S2 -= common
	M2 -= common
	-- below a power of two the next value down is only half as far
	if nFractBits == 1 then
		M2 -= 1
	end
	if M2 < 0 then
		B2 -= M2
		S2 -= M2
		M2 = 0
	end

	-- 32-bit ints, longs, or exact
	local bBits = nFractBits + B2 + n5Bits(B5)
	local tenSBits = S2 + 1 + n5Bits(S5 + 1)
	local width: number? = nil
	if bBits < 32 and tenSBits < 32 then
		width = 32
	elseif bBits < 64 and tenSBits < 64 then
		width = 64
	end
	local b = mulPow52(big(odd), B5, B2)
	local s = mulPow52({ 1 }, S5, S2)
	local m = mulPow52({ 1 }, M5, M2)
	local tenS = mulSmall(s, 10)
	if width then
		b, s, m, tenS = wrap(b, width), wrap(s, width), wrap(m, width), wrap(tenS, width)
	end

	-- one digit: b / s, and b becomes 10 * (b mod s)
	local function nextDigit(): number
		local q = 0
		while cmp(b, s) >= 0 do
			b = sub(b, s)
			q += 1
		end
		b = mulSmall(b, 10)
		return q
	end
	local function scaleM()
		m = mulSmall(m, 10)
		if width then
			m = wrap(m, width)
		end
	end
	-- low: the rest is below M; high: the rest is within M of the next digit
	local function test(): (boolean, boolean)
		if width then
			return less(b, m, width), less(tenS, wrap(add(b, m), width), width)
		end
		return cmp(b, m) < 0, cmp(add(b, m), tenS) >= 0
	end

	local digits = {}
	local q = nextDigit()
	scaleM()
	local low, high = test()
	if q == 0 and not high then
		-- the estimate was one too high
		decExp -= 1
	else
		table.insert(digits, q)
	end
	-- E notation keeps at least two digits
	if decExp < -3 or decExp >= 8 then
		low, high = false, false
	end
	while not low and not high do
		q = nextDigit()
		scaleM()
		if width and (#m == 0 or negative(m, width)) then
			-- M grew past the int or long range
			low, high = true, true
		else
			low, high = test()
		end
		table.insert(digits, q)
	end

	-- the rest against half a digit: 2 * rest - 10 * S, as the same int, long or exact value
	local restVsHalf = 0
	if width then
		local diff = wrap(add(wrap(mulSmall(b, 2), width), sub(TWO[width], tenS)), width)
		restVsHalf = if #diff == 0 then 0 elseif negative(diff, width) then -1 else 1
	elseif high and low then
		restVsHalf = cmp(mulSmall(b, 2), tenS)
	end

	local exponent = decExp + 1
	local roundUp = false
	if high then
		if low then
			if restVsHalf == 0 then
				roundUp = digits[#digits] % 2 == 1
			else
				roundUp = restVsHalf > 0
			end
		else
			roundUp = true
		end
	end
	if roundUp then
		local i = #digits
		while digits[i] == 9 and i > 1 do
			digits[i] = 0
			i -= 1
		end
		if digits[i] == 9 then
			-- every digit was 9: a 1 and zeros, one place up
			exponent += 1
			digits[1] = 1
		else
			digits[i] += 1
		end
	end
	return digits, exponent
end

-- the text for the digits d1 d2 ... and the point after `exponent` of them
local function layout(neg: boolean, digits: { number }, exponent: number): string
	local all = table.concat(digits)
	local n = #digits
	local s
	if exponent > 0 and exponent < 8 then
		local whole = math.min(n, exponent)
		s = string.sub(all, 1, whole)
		if whole < exponent then
			s ..= string.rep("0", exponent - whole) .. ".0"
		else
			s ..= "." .. (if whole < n then string.sub(all, whole + 1) else "0")
		end
	elseif exponent <= 0 and exponent > -3 then
		s = "0." .. string.rep("0", -exponent) .. all
	else
		s = string.sub(all, 1, 1)
			.. "."
			.. (if n > 1 then string.sub(all, 2) else "0")
			.. "E"
			.. string.format("%d", exponent - 1)
	end
	return if neg then "-" .. s else s
end

local function bits(v: number): number
	local n = 0
	while v >= 1 do
		v //= 2
		n += 1
	end
	return n
end

local buf = buffer.create(8)

-- Double.toString(x)
function FloatToString.double(x: number): string
	if x ~= x then
		return "NaN"
	elseif x == math.huge then
		return "Infinity"
	elseif x == -math.huge then
		return "-Infinity"
	end
	buffer.writef64(buf, 0, x)
	local lo, hi = buffer.readu32(buf, 0), buffer.readu32(buf, 4)
	local neg = hi >= 2 ^ 31
	local binExp = (hi // 2 ^ 20) % 2048
	local fract = (hi % 2 ^ 20) * 2 ^ 32 + lo
	local nSignificant
	if binExp == 0 then
		if fract == 0 then
			return if neg then "-0.0" else "0.0"
		end
		-- subnormal: shifted up until bit 52 is set
		local leadingZeros = 64 - bits(fract)
		local shift = leadingZeros - 11
		fract *= 2 ^ shift
		binExp = 1 - shift
		nSignificant = 64 - leadingZeros
	else
		fract += 2 ^ 52
		nSignificant = 53
	end
	local digits, exponent = generate(binExp - 1023, fract, nSignificant)
	return layout(neg, digits, exponent)
end

-- Float.toString(x), x a float's value
function FloatToString.float(x: number): string
	if x ~= x then
		return "NaN"
	elseif x == math.huge then
		return "Infinity"
	elseif x == -math.huge then
		return "-Infinity"
	end
	buffer.writef32(buf, 0, x)
	local v = buffer.readu32(buf, 0)
	local neg = v >= 2 ^ 31
	local binExp = (v // 2 ^ 23) % 256
	local fract = v % 2 ^ 23
	local nSignificant
	if binExp == 0 then
		if fract == 0 then
			return if neg then "-0.0" else "0.0"
		end
		local leadingZeros = 32 - bits(fract)
		local shift = leadingZeros - 8
		fract *= 2 ^ shift
		binExp = 1 - shift
		nSignificant = 32 - leadingZeros
	else
		fract += 2 ^ 23
		nSignificant = 24
	end
	-- the float's 24 bits placed where a double's 53 are
	local digits, exponent = generate(binExp - 127, fract * 2 ^ 29, nSignificant)
	return layout(neg, digits, exponent)
end

return FloatToString
