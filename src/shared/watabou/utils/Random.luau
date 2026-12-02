--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Random.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A stack of generators, each one java.util.Random exactly (the same 48-bit LCG, so a seed gives
-- the original's sequence), seeds scrambled with the original's MX3. Float arithmetic is rounded
-- to float32 where the original computes in float. Checked against the compiled original by
-- tests/spec/random.spec.luau (tools/oracle/RandomOracle.java and RandomApiOracle.java).

local Long = require(script.Parent.Parent.Parent.java.Long)
local Jm = require(script.Parent.Parent.Parent.java.Jm)

local Random = {}

local floor = math.floor
local f32 = Jm.f32
local TWO16, TWO24, TWO31, TWO32, TWO48 = 65536, 16777216, 2147483648, 4294967296, 281474976710656

-- ---------- scrambleSeed ----------

-- The original's scrambleSeed (MX3 by Jon Maiga, CC0) on a long given as halves.
local MXHI, MXLO = 0xbea225f9, 0xeb34556d
local function scramble(hi: number, lo: number): (number, number)
	hi, lo = Long.xor(hi, lo, Long.ushr(hi, lo, 32))
	hi, lo = Long.mul(hi, lo, MXHI, MXLO)
	hi, lo = Long.xor(hi, lo, Long.ushr(hi, lo, 29))
	hi, lo = Long.mul(hi, lo, MXHI, MXLO)
	hi, lo = Long.xor(hi, lo, Long.ushr(hi, lo, 32))
	hi, lo = Long.mul(hi, lo, MXHI, MXLO)
	return Long.xor(hi, lo, Long.ushr(hi, lo, 29))
end
Random.scramble = scramble

-- ---------- java.util.Random ----------

-- the multiplier 0x5DEECE66D in 24-bit halves
local MHI, MLO = 0x5DE, 0xECE66D

local JRandom = {}
JRandom.__index = JRandom
Random.JRandom = JRandom

-- A generator seeded with a long given as halves (new java.util.Random(seed)).
function JRandom.fromLong(hi: number, lo: number)
	-- (seed ^ 0x5DEECE66D) & (2^48 - 1)
	local lo2 = bit32.bxor(lo, 0xDEECE66D)
	local hi2 = bit32.bxor(hi, 0x5)
	local low48 = (hi2 % TWO16) * TWO32 + lo2
	return setmetatable({ shi = floor(low48 / TWO24), slo = low48 % TWO24 }, JRandom)
end

-- A generator with a seed from the clock (new java.util.Random()). Unseeded numbers need not match
-- Java's, only differ between calls.
local unique = 0
function JRandom.unseeded()
	unique += 1
	local s = (floor(os.clock() * 1e6) + os.time() * 1000003 + unique * 2654435761) % TWO48
	return JRandom.fromLong(floor(s / TWO32), s % TWO32)
end

-- next(bits): the top `bits` of the 48-bit state after a step, as an unsigned number.
function JRandom.next(self, bits: number): number
	local t = self.slo * MLO + 0xB
	local lo = t % TWO24
	local carry = floor(t / TWO24)
	local mid = (self.shi * MLO + self.slo * MHI + carry) % TWO24
	self.shi, self.slo = mid, lo
	local state = mid * TWO24 + lo
	return floor(state / 2 ^ (48 - bits))
end

local function signed32(v: number): number
	return if v >= TWO31 then v - TWO32 else v
end

function JRandom.nextInt(self, bound: number?): number
	if bound == nil then
		return signed32(self:next(32))
	end
	local r = self:next(31)
	local m = bound - 1
	if bit32.band(bound, m) == 0 then
		-- a power of two: (bound * r) >> 31
		return floor(bound * r / TWO31)
	end
	local u = r
	r = u % bound
	while u - r + m >= TWO31 do
		u = self:next(31)
		r = u % bound
	end
	return r
end

-- nextLong as halves: ((long) next(32) << 32) + next(32), the second taken as a signed int.
function JRandom.nextLongHalves(self): (number, number)
	local a = self:next(32)
	local b = signed32(self:next(32))
	if b >= 0 then
		return a, b
	end
	-- adding a negative int: subtract one from the high half and wrap the low
	return (a - 1) % TWO32, b + TWO32
end

function JRandom.nextFloat(self): number
	return self:next(24) / TWO24
end

function JRandom.nextBoolean(self): boolean
	return self:next(1) ~= 0
end

function JRandom.nextDouble(self): number
	return (self:next(26) * 134217728 + self:next(27)) / 9007199254740992
end

-- ---------- the original's Random: a stack of generators ----------

-- the top of the stack is the last element; the base (unseeded) generator is the first
local generators: { any } = {}

function Random.resetGenerators()
	generators = { JRandom.unseeded() }
end
Random.resetGenerators()

-- pushGenerator() / pushGenerator(long seed). A seed beyond 2^53 is a Long.box, or halves (hi, lo).
function Random.pushGenerator(seed: any?, lo: number?)
	if type(seed) == "table" then
		seed, lo = seed.hi, seed.lo
	end
	if seed == nil then
		table.insert(generators, JRandom.unseeded())
		return
	end
	local hi: number, low: number
	if lo ~= nil then
		hi, low = seed, lo
	else
		hi, low = Long.fromNumber(seed)
	end
	hi, low = scramble(hi, low)
	table.insert(generators, JRandom.fromLong(hi, low))
end

function Random.popGenerator()
	if #generators == 1 then
		warn("tried to pop the last random number generator!")
	else
		table.remove(generators)
	end
end

local function gen(useStack: boolean?): any
	if useStack == false then
		return generators[1]
	end
	return generators[#generators]
end
Random._top = gen

-- Float(): [0, 1). Float(max): [0, max). Float(min, max): [min, max). A boolean argument picks the
-- stack (true) or the base generator (false), as the original's Float(boolean) does.
function Random.Float(a: any?, b: number?): number
	if a == nil or type(a) == "boolean" then
		return gen(a):nextFloat()
	end
	if b == nil then
		return f32(gen():nextFloat() * a)
	end
	return f32(a + f32(gen():nextFloat() * f32(b - a)))
end

-- A triangularly distributed float in [min, max).
function Random.NormalFloat(min: number, max: number): number
	local d = f32(max - min)
	local x = f32(gen():nextFloat() * d)
	local y = f32(gen():nextFloat() * d)
	return f32(min + f32(f32(x + y) / 2))
end

-- Int(): any int. Int(max): [0, max), 0 when max <= 0 without drawing. Int(min, max): [min, max).
-- A boolean as the last argument picks the stack (true) or the base generator (false).
function Random.Int(a: any?, b: any?): number
	if a == nil or type(a) == "boolean" then
		return gen(a):nextInt()
	end
	if b == nil or type(b) == "boolean" then
		if a <= 0 then
			return 0
		end
		return gen(b):nextInt(a)
	end
	return a + Random.Int(b - a)
end

-- [min, max]
function Random.IntRange(min: number, max: number): number
	return min + Random.Int(max - min + 1)
end

-- A triangularly distributed int in [min, max].
function Random.NormalIntRange(min: number, max: number): number
	local f1 = gen():nextFloat()
	local f2 = gen():nextFloat()
	return min + Jm.toInt(f32(f32(f32(f1 + f2) * (max - min + 1)) / 2))
end

-- An inversely triangular int in [min, max].
function Random.InvNormalIntRange(min: number, max: number): number
	local roll1 = gen():nextFloat()
	local roll2 = gen():nextFloat()
	local roll = if math.abs(f32(roll1 - 0.5)) >= math.abs(f32(roll2 - 0.5)) then roll1 else roll2
	return min + Jm.toInt(f32(roll * (max - min + 1)))
end

-- (hi * 2^32 + lo) % m for a non-negative long and 0 < m < 2^52, exactly.
local function mod64(hi: number, lo: number, m: number): number
	-- feed the 64 bits from the top in chunks small enough that r * 2^chunk stays exact
	local bitsOfM = 1
	while 2 ^ bitsOfM <= m do
		bitsOfM += 1
	end
	local chunk = math.max(1, 52 - bitsOfM)
	local r = 0
	local pos = 64
	while pos > 0 do
		local take = math.min(chunk, pos)
		pos -= take
		-- bits [pos, pos + take) of the value
		local h, l = Long.ushr(hi, lo, pos)
		local part = l % 2 ^ take
		if take > 32 then
			part += (h % 2 ^ (take - 32)) * TWO32
		end
		r = (r * 2 ^ take + part) % m
	end
	return r
end

-- Long(): a random long as halves (hi, lo). Long(max): [0, max) for max below 2^52, as a number.
function Random.Long(max: number?, useStack: boolean?): any
	local hi, lo = gen(useStack):nextLongHalves()
	if max == nil then
		return hi, lo
	end
	-- if negative, add Long.MAX_VALUE
	if hi >= TWO31 then
		hi, lo = Long.add(hi, lo, 0x7FFFFFFF, 0xFFFFFFFF)
	end
	return mod64(hi, lo, max)
end

-- chances(float[]): an index weighted by the array (negatives count as 0); -1 when the sum is 0.
function Random.chances(chances: any): number
	local length = chances.length
	local sum = 0
	for i = 0, length - 1 do
		sum = f32(sum + math.max(0, chances[i]))
	end
	if sum <= 0 then
		return -1
	end
	local value = Random.Float(sum)
	sum = 0
	for i = 0, length - 1 do
		sum = f32(sum + math.max(0, chances[i]))
		if value < sum then
			return i
		end
	end
	return -1
end

-- chances(HashMap<K, Float>): a key weighted by its value, in the map's keySet order.
function Random.chancesMap(chances: any): any
	local keys, probs = {}, {}
	for k, p in chances do
		table.insert(keys, k)
		table.insert(probs, p)
	end
	local size = #keys
	local sum = 0
	for i = 1, size do
		sum = f32(sum + probs[i])
	end
	if sum <= 0 then
		return nil
	end
	local value = Random.Float(sum)
	sum = probs[1]
	for i = 1, size do
		if value < sum then
			return keys[i]
		end
		-- the original reads probs[i + 1] past the end here and throws; nothing is left to return
		local nextProb = probs[i + 1]
		if nextProb == nil then
			return nil
		end
		sum = f32(sum + nextProb)
	end
	return nil
end

-- index(collection)
function Random.index(collection: any): number
	return Random.Int(collection:size())
end

-- oneOf(a, b, c, ...)
function Random.oneOf(...: any): any
	local n = select("#", ...)
	return (select(Random.Int(n) + 1, ...))
end

-- element(T[]), element(T[], max) and element(Collection)
function Random.element(c: any, max: number?): any
	if c.length ~= nil then
		return c[Random.Int(max or c.length)]
	end
	local size = c:size()
	if size <= 0 then
		return nil
	end
	local items = {}
	for _, x in c do
		table.insert(items, x)
	end
	return items[Random.Int(size) + 1]
end

-- shuffle(List): Collections.shuffle with the generator on top of the stack, from the end.
function Random.shuffleList(list: any)
	local g = gen()
	local a = list._a
	for i = list._n, 2, -1 do
		local j = g:nextInt(i) + 1
		a[i], a[j] = a[j], a[i]
	end
end

-- shuffle(T[]) and shuffle(U[], V[]): the original's own forward shuffle, both arrays in step.
function Random.shuffle(u: any, v: any?)
	local n = u.length
	for i = 0, n - 2 do
		local j = Random.Int(i, n)
		if j ~= i then
			u[i], u[j] = u[j], u[i]
			if v then
				v[i], v[j] = v[j], v[i]
			end
		end
	end
end

return Random
