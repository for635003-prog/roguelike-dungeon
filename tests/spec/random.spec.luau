-- The port of watabou Random gives Java's numbers: every value in tests/fixtures/random.txt
-- (printed by tools/oracle/RandomOracle.java) must come out the same.
local fs = require("@lune/fs")
local L = require("../lib/load")
local Random = L.shared("watabou/utils/Random")

local TWO16, TWO32 = 65536, 4294967296

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- A decimal long (any of the 2^64) to two's-complement halves, without going through a double.
local function parseLong(s: string): (number, number)
	local neg = string.sub(s, 1, 1) == "-"
	local digits = if neg then string.sub(s, 2) else s
	local limbs = { 0, 0, 0, 0 } -- 16-bit, low first
	for i = 1, #digits do
		local carry = tonumber(string.sub(digits, i, i)) :: number
		for k = 1, 4 do
			local v = limbs[k] * 10 + carry
			limbs[k] = v % TWO16
			carry = v // TWO16
		end
	end
	if neg then
		local carry = 1
		for k = 1, 4 do
			local v = (TWO16 - 1 - limbs[k]) + carry
			limbs[k] = v % TWO16
			carry = v // TWO16
		end
	end
	return limbs[4] * TWO16 + limbs[3], limbs[2] * TWO16 + limbs[1]
end

-- Halves back to a signed decimal string.
local function longString(hi: number, lo: number): string
	local neg = hi >= 2 ^ 31
	local limbs = { lo % TWO16, lo // TWO16, hi % TWO16, hi // TWO16 }
	if neg then
		local carry = 1
		for k = 1, 4 do
			local v = (TWO16 - 1 - limbs[k]) + carry
			limbs[k] = v % TWO16
			carry = v // TWO16
		end
	end
	local out = {}
	repeat
		local rem = 0
		local zero = true
		for k = 4, 1, -1 do
			local v = rem * TWO16 + limbs[k]
			limbs[k] = v // 10
			rem = v % 10
			if limbs[k] ~= 0 then
				zero = false
			end
		end
		table.insert(out, 1, tostring(rem))
	until zero
	return (if neg then "-" else "") .. table.concat(out)
end

local function floatBits(x: number): number
	local u = string.unpack("<I4", string.pack("<f", x))
	return if u >= 2 ^ 31 then u - TWO32 else u
end

local function doubleBits(x: number): string
	local lo, hi = string.unpack("<I4I4", string.pack("<d", x))
	return longString(hi, lo)
end

local function lines(): { { string } }
	local out = {}
	for line in string.gmatch(fs.readFile("tests/fixtures/random.txt"), "[^\r\n]+") do
		local words = {}
		for w in string.gmatch(line, "%S+") do
			table.insert(words, w)
		end
		table.insert(out, words)
	end
	return out
end

return {
	["long strings round-trip"] = function()
		for _, s in
			{
				"0",
				"1",
				"-1",
				"9007199254740993",
				"-5764607523034234880",
				"9223372036854775807",
				"-9223372036854775808",
			}
		do
			local hi, lo = parseLong(s)
			check(longString(hi, lo) == s, "round trip " .. s .. " -> " .. longString(hi, lo))
		end
	end,
	["scrambled seeds and java.util.Random sequences match Java"] = function()
		local rows = lines()
		check(#rows == 7, "seven seeds in the fixture")
		for _, w in rows do
			local hi, lo = parseLong(w[2])
			local shi, slo = Random.scramble(hi, lo)
			check(longString(shi, slo) == w[4], `scramble {w[2]}: {longString(shi, slo)} vs {w[4]}`)
			local r = Random.JRandom.fromLong(shi, slo)
			local i = 5
			local n = 0
			while i <= #w do
				local kind, want = w[i], w[i + 1]
				local got
				if kind == "int" then
					got = tostring(r:nextInt())
				elseif kind == "intn" then
					local bound = if n < 5 then 10 + n * 97 elseif n == 5 then 2 ^ 20 else 1000000007
					n += 1
					got = tostring(r:nextInt(bound))
				elseif kind == "float" then
					got = tostring(floatBits(r:nextFloat()))
				elseif kind == "long" then
					got = longString(r:nextLongHalves())
				elseif kind == "bool" then
					got = if r:nextBoolean() then "1" else "0"
				elseif kind == "double" then
					got = doubleBits(r:nextDouble())
				end
				check(got == want, `seed {w[2]} {kind} #{(i - 3) // 2}: {got} vs {want}`)
				i += 2
			end
		end
	end,
	["the generator stack seeds through scramble and pops back"] = function()
		Random.pushGenerator(42)
		local a = Random.Int(1000000)
		Random.popGenerator()
		Random.pushGenerator(42)
		check(Random.Int(1000000) == a, "same seed, same first int")
		local _ = Random.Float()
		Random.pushGenerator(7)
		Random.popGenerator()
		Random.popGenerator()
	end,
	["every Random method matches the compiled original"] = function()
		local J = L.shared("J")
		local Class = J.Class
		local text = fs.readFile("tests/fixtures/random_api.txt")
		local rows = 0
		for line in string.gmatch(text, "[^\r\n]+") do
			rows += 1
			local w = {}
			for t in string.gmatch(line, "%S+") do
				table.insert(w, t)
			end
			local seed = tonumber(w[2]) :: number
			Random.pushGenerator(seed)
			local i = 3
			local ch = J.JArray.of(0.5, 0, 3.25, -1, J.Jm.f32(1.1))
			local m = Class.make(J.LinkedHashMap)
			m:put("a", 1.5)
			m:put("b", 0.25)
			m:put("c", 4)
			local count: { [string]: number } = {}
			local function nth(tag: string): number
				count[tag] = (count[tag] or 0) + 1
				return count[tag] - 1
			end
			while w[i] ~= "end" do
				local tag = w[i]
				local got, want
				if tag == "SL" or tag == "SA" then
					local list = {}
					for k = 0, 8 do
						list[k + 1] = k
					end
					local out
					if tag == "SL" then
						local l = J.ArrayList.of(table.unpack(list))
						Random.shuffleList(l)
						out = l:toList()
					else
						local a = J.JArray.from(list)
						Random.shuffle(a)
						out = J.JArray.toList(a)
					end
					got = table.concat(out, " ")
					want = table.concat(w, " ", i + 1, i + 9)
					i += 10
				else
					want = w[i + 1]
					local k = nth(tag)
					if tag == "F" then
						got = tostring(floatBits(Random.Float()))
					elseif tag == "Fm" then
						got = tostring(floatBits(Random.Float(J.Jm.f32(3.7))))
					elseif tag == "Fmm" then
						got = tostring(floatBits(Random.Float(-2.5, J.Jm.f32(9.1))))
					elseif tag == "NF" then
						got = tostring(floatBits(Random.NormalFloat(J.Jm.f32(0.3), J.Jm.f32(7.9))))
					elseif tag == "I" then
						got = tostring(Random.Int())
					elseif tag == "Im" then
						got = tostring(Random.Int(17 + k * 1000))
					elseif tag == "Imm" then
						got = tostring(Random.Int(-40, 25 + k))
					elseif tag == "IR" then
						got = tostring(Random.IntRange(3, 12 + k))
					elseif tag == "NIR" then
						got = tostring(Random.NormalIntRange(1, 4 + k * 3))
					elseif tag == "INIR" then
						got = tostring(Random.InvNormalIntRange(2, 9 + k))
					elseif tag == "L" then
						got = longString(Random.Long())
					elseif tag == "Lm" then
						got = string.format("%d", Random.Long(5429503678976))
					elseif tag == "Lm2" then
						got = string.format("%d", Random.Long(1000 + k))
					elseif tag == "C" then
						got = tostring(Random.chances(ch))
					elseif tag == "CM" then
						got = tostring(Random.chancesMap(m))
					end
					i += 2
				end
				check(got == want, `seed {seed} {tag}: {got} vs {want}`)
			end
			Random.popGenerator()
		end
		check(rows == 3, "three seeds in the fixture")
	end,
}
