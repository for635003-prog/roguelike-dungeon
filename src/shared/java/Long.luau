--!native
-- Java long arithmetic on two unsigned 32-bit halves (hi, lo), for the few places where a long can
-- exceed the 2^53 a double holds exactly: seeds, seed scrambling, libGDX's Fibonacci hashing.

local Long = {}

local floor = math.floor
local TWO16, TWO31, TWO32 = 65536, 2147483648, 4294967296

-- A whole number (|n| < 2^53) as two's-complement halves.
function Long.fromNumber(n: number): (number, number)
	if n >= 0 then
		return floor(n / TWO32) % TWO32, n % TWO32
	end
	local m = -n
	local hi, lo = TWO32 - 1 - floor(m / TWO32) % TWO32, TWO32 - 1 - m % TWO32
	lo += 1
	if lo == TWO32 then
		lo = 0
		hi = (hi + 1) % TWO32
	end
	return hi, lo
end

-- Halves as a signed number (exact while it fits in 53 bits).
function Long.toNumber(hi: number, lo: number): number
	if hi >= TWO31 then
		return -((TWO32 - 1 - hi) * TWO32 + (TWO32 - lo))
	end
	return hi * TWO32 + lo
end

-- The low 64 bits of a * b.
function Long.mul(ahi: number, alo: number, bhi: number, blo: number): (number, number)
	local a0, a1, a2, a3 = alo % TWO16, floor(alo / TWO16), ahi % TWO16, floor(ahi / TWO16)
	local b0, b1, b2, b3 = blo % TWO16, floor(blo / TWO16), bhi % TWO16, floor(bhi / TWO16)
	local c0 = a0 * b0
	local c1 = a1 * b0 + a0 * b1
	local c2 = a2 * b0 + a1 * b1 + a0 * b2
	local c3 = a3 * b0 + a2 * b1 + a1 * b2 + a0 * b3
	local r0 = c0 % TWO16
	c1 += floor(c0 / TWO16)
	local r1 = c1 % TWO16
	c2 += floor(c1 / TWO16)
	local r2 = c2 % TWO16
	c3 += floor(c2 / TWO16)
	local r3 = c3 % TWO16
	return r3 * TWO16 + r2, r1 * TWO16 + r0
end

-- a + b, wrapping.
function Long.add(ahi: number, alo: number, bhi: number, blo: number): (number, number)
	local lo = alo + blo
	local carry = 0
	if lo >= TWO32 then
		lo -= TWO32
		carry = 1
	end
	return (ahi + bhi + carry) % TWO32, lo
end

-- a >>> n, n in 0..63.
function Long.ushr(hi: number, lo: number, n: number): (number, number)
	if n == 0 then
		return hi, lo
	elseif n >= 32 then
		return 0, bit32.rshift(hi, n - 32)
	end
	return bit32.rshift(hi, n), bit32.bor(bit32.rshift(lo, n), bit32.lshift(hi, 32 - n))
end

function Long.xor(ahi: number, alo: number, bhi: number, blo: number): (number, number)
	return bit32.bxor(ahi, bhi), bit32.bxor(alo, blo)
end

-- A signed decimal string.
function Long.toString(hi: number, lo: number): string
	local neg = hi >= TWO31
	local limbs = { lo % TWO16, floor(lo / TWO16), hi % TWO16, floor(hi / TWO16) }
	if neg then
		local carry = 1
		for k = 1, 4 do
			local v = (TWO16 - 1 - limbs[k]) + carry
			limbs[k] = v % TWO16
			carry = floor(v / TWO16)
		end
	end
	local out = {}
	repeat
		local rem = 0
		local zero = true
		for k = 4, 1, -1 do
			local v = rem * TWO16 + limbs[k]
			limbs[k] = floor(v / 10)
			rem = v % 10
			if limbs[k] ~= 0 then
				zero = false
			end
		end
		table.insert(out, 1, tostring(rem))
	until zero
	return (if neg then "-" else "") .. table.concat(out)
end

-- A signed decimal string as halves (any of the 2^64 values).
function Long.parse(s: string): (number, number)
	local neg = string.sub(s, 1, 1) == "-"
	local digits = if neg then string.sub(s, 2) else s
	local limbs = { 0, 0, 0, 0 }
	for i = 1, #digits do
		local carry = tonumber(string.sub(digits, i, i)) :: number
		for k = 1, 4 do
			local v = limbs[k] * 10 + carry
			limbs[k] = v % TWO16
			carry = floor(v / TWO16)
		end
	end
	if neg then
		local carry = 1
		for k = 1, 4 do
			local v = (TWO16 - 1 - limbs[k]) + carry
			limbs[k] = v % TWO16
			carry = floor(v / TWO16)
		end
	end
	return limbs[4] * TWO16 + limbs[3], limbs[2] * TWO16 + limbs[1]
end

-- A long that can hold any 64-bit value, as one value (docs/PORTING.md section 5): a frozen
-- { hi, lo } table. Equal values are the same table (boxes are interned), so == compares them by
-- value and a HashMap keyed by them behaves as Java's HashMap<Long, ...>. Longs known to stay
-- below 2^53 are plain numbers.
local interned: { [string]: any } = setmetatable({}, { __mode = "v" }) :: any
function Long.box(hi: number, lo: number): { hi: number, lo: number }
	local key = hi .. ":" .. lo
	local v = interned[key]
	if v == nil then
		v = table.freeze({ hi = hi, lo = lo, __long = true })
		interned[key] = v
	end
	return v
end

function Long.unbox(v: { hi: number, lo: number }): (number, number)
	return v.hi, v.lo
end

function Long.isBox(v: any): boolean
	return type(v) == "table" and rawget(v, "__long") == true
end

-- Long.hashCode: (int)(value ^ (value >>> 32)), as an unsigned 32-bit number
function Long.hashCode(v: { hi: number, lo: number }): number
	return bit32.bxor(v.hi, v.lo)
end

function Long.equals(a: { hi: number, lo: number }, b: { hi: number, lo: number }): boolean
	return a.hi == b.hi and a.lo == b.lo
end

return Long
