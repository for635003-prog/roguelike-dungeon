-- Jm.fstr (Float.toString) and Jm.dstr (Double.toString) against the JDK 17 every oracle runs on
-- (tests/fixtures/float_string.txt, printed by tools/oracle/FloatStringOracle.java:
-- bash tools/oracle/run-float-string.sh). Each line gives a value's bits in hex and Java's text:
-- NaN, the infinities, both zeros, the extremes, subnormals, every power of ten and of two with its
-- neighbours and both signs, the plain-to-E-notation boundaries (10^-3 and 10^7), whole numbers,
-- short decimals, floats widened to double, and pseudo-random bit patterns and values.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Jm = J.Jm

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local floats: { { any } } = {}
local doubles: { { any } } = {}
local buf = buffer.create(8)
for line in string.gmatch(fs.readFile("tests/fixtures/float_string.txt"), "[^\r\n]+") do
	local kind, hex, text = string.match(line, "^([FD]) (%x+) (%S+)$")
	if kind == "F" then
		buffer.writeu32(buf, 0, tonumber(hex, 16) :: number)
		table.insert(floats, { buffer.readf32(buf, 0), text, hex })
	elseif kind == "D" then
		local padded = string.rep("0", 16 - #(hex :: string)) .. hex
		buffer.writeu32(buf, 0, tonumber(string.sub(padded, 9, 16), 16) :: number)
		buffer.writeu32(buf, 4, tonumber(string.sub(padded, 1, 8), 16) :: number)
		table.insert(doubles, { buffer.readf64(buf, 0), text, hex })
	end
end

local function sweep(cases: { { any } }, f: (number) -> string, what: string)
	local bad = {}
	for _, c in cases do
		local got = f(c[1])
		if got ~= c[2] then
			table.insert(bad, `{c[3]}: got {got}, want {c[2]}`)
		end
	end
	check(#bad == 0, `{what}: {#bad} of {#cases} differ\n  ` .. table.concat(bad, "\n  ", 1, math.min(#bad, 20)))
end

local tests = {}

tests["Float.toString for every value in the fixture"] = function()
	check(#floats > 10000, "the fixture's float lines")
	sweep(floats, Jm.fstr, "Jm.fstr")
end

tests["Double.toString for every value in the fixture"] = function()
	check(#doubles > 10000, "the fixture's double lines")
	sweep(doubles, Jm.dstr, "Jm.dstr")
end

tests["string concatenation and %s print a float as Float.toString"] = function()
	-- Jm.str: whole numbers as ints, anything else as a float
	for _, c in floats do
		local v = c[1]
		if v == v and v ~= math.floor(v) then
			check(Jm.str(v) == c[2], `Jm.str {c[3]}: got {Jm.str(v)}, want {c[2]}`)
			check(Jm.format("%s", v) == c[2], `Jm.format %s {c[3]}`)
		end
	end
	check(Jm.str(Jm.f32(5.222559e-4)) == "5.222559E-4", "a decay below 10^-3")
	check(Jm.str(-7) == "-7", "an int")
end

return tests
