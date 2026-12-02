-- Bundle, Bundlable and FileUtils against the original. tests/fixtures/bundle.txt is printed by
-- tools/oracle/BundleOracle.java (the original Bundle.java on org.json 20170516); the port's side
-- of every case is tests/lib/bundle_cases.luau. To regenerate, from the repository root:
--   lune run tools/oracle/bundle_port
--   tools/oracle/run-bundle.sh > tests/fixtures/bundle.txt
local fs = require("@lune/fs")
local L = require("../lib/load")
local cases = require("../lib/bundle_cases")
local J = L.shared("J")
local Class = J.Class
local Bundle = J.Bundle
local FileUtils = J.FileUtils
local Json = J.Json
local Long = J.Long

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- the same lines, or the first difference
local function same(got: { string }, want: { string }, label: string)
	for i = 1, math.max(#got, #want) do
		if got[i] ~= want[i] then
			error(
				string.format("%s: line %d differs\n got  %s\n want %s", label, i, tostring(got[i]), tostring(want[i])),
				2
			)
		end
	end
end

local sections = cases.sections(fs.readFile("tests/fixtures/bundle.txt"))
local function section(name: string): { string }
	for _, s in sections do
		if s.name == name then
			return s.lines
		end
	end
	error("no section " .. name)
end
local function all(name: string): { { string } }
	local out = {}
	for _, s in sections do
		if s.name == name then
			table.insert(out, s.lines)
		end
	end
	return out
end

local javaListing = section("java.listing")

local function lines(s: string): { string }
	local out = {}
	for line in string.gmatch(s .. "\n", "([^\n]*)\n") do
		table.insert(out, line)
	end
	return out
end

-- The original's text as the port writes the same values: whole-numbered doubles as integers.
-- Nothing else may differ (longs are digits on both sides, issue #28).
local function asPortWrites(text: string): string
	local out = {}
	local i, n = 1, #text
	while i <= n do
		local c = string.sub(text, i, i)
		if c == '"' then
			local j = i + 1
			while true do
				local d = string.sub(text, j, j)
				if d == "\\" then
					j += 2
				elseif d == '"' then
					break
				else
					j += 1
				end
			end
			table.insert(out, string.sub(text, i, j))
			i = j + 1
		elseif string.find(c, "[%-%d]") then
			local raw = string.match(text, "^[^,%]}]+", i) :: string
			local token = raw
			local v = tonumber(token) :: number
			if string.find(token, "E") and v == math.floor(v) and math.abs(v) <= 2 ^ 53 then
				token = string.format("%d", v)
			end
			table.insert(out, token)
			i += #raw
		else
			table.insert(out, c)
			i += 1
		end
	end
	return table.concat(out)
end

local function withStore(fn: (any) -> ())
	local store = FileUtils.MemoryStore.new()
	FileUtils.setDefaultFileProperties(store, "")
	cases.withReports(function()
		fn(store)
	end)
end

return {
	-- ---------- against the original ----------

	["the original's file reads back with the same values"] = function()
		local text = section("java.text")[1]
		same(cases.dump(Bundle.read(text)), javaListing, "read of the original's text")
	end,

	["the original's gzip file reads back with the same values"] = function()
		local gz = cases.unbase64(section("java.gzip")[1])
		check(string.byte(gz, 1) == 0x1f and string.byte(gz, 2) == 0x8b, "the fixture is gzip")
		same(cases.dump(Bundle.read(gz)), javaListing, "read of the original's gzip")
		same(section("java.gzip.listing"), javaListing, "the original reads its own gzip")
	end,

	["gzip files with fixed and dynamic codes inflate"] = function()
		local gz = all("gzip")
		check(#gz == 2, "two gzip samples")
		for k, s in gz do
			local data = cases.unbase64(s[1])
			local b = cases.withReports(function()
				return Bundle.read(data)
			end)
			same(cases.dumpAny(b), table.move(s, 2, #s, 1, {}), "gzip sample " .. k)
		end
	end,

	["the original reads the port's files with the same values"] = function()
		local text, gz = cases.portFiles()
		check(text == fs.readFile("tests/fixtures/bundle_port.json"), "bundle_port.json is stale: regenerate it")
		check(
			cases.base64(gz) == string.gsub(fs.readFile("tests/fixtures/bundle_port_gz.b64"), "%s", ""),
			"bundle_port_gz.b64 is stale: regenerate it"
		)
		same(section("port.listing"), javaListing, "the original reading the port's text")
		same(section("port.gzip.listing"), javaListing, "the original reading the port's gzip")
	end,

	["the port writes the original's text"] = function()
		local text = cases.withReports(function()
			return Bundle.write(cases.build())
		end)
		check(text == asPortWrites(section("java.text")[1]), "the port's text is not the original's")
		local nested = cases.withReports(function()
			return cases.nested():toString()
		end)
		check(nested == section("nested.text")[1], "nested bundle text:\n" .. nested)
	end,

	["values round trip through the port, plain and gzip"] = function()
		for _, compressed in { false, true } do
			local data = cases.withReports(function()
				return Bundle.write(cases.build(), compressed)
			end)
			same(cases.dump(Bundle.read(data)), javaListing, "round trip, compressed " .. tostring(compressed))
		end
	end,

	["values no JSON holds are reported, as the original reports them"] = function()
		local before = cases.reports()
		cases.withReports(cases.build)
		check(cases.reports() - before == 3, "reports while building: " .. (cases.reports() - before))
		check(section("build")[1] == "reports 3", "the original reports 3")
	end,

	["strict JSON texts read as the original reads them"] = function()
		local literals = all("literal")
		check(#literals == 21, "literal cases: " .. #literals)
		for k, s in literals do
			local want = table.move(s, 2, #s, 1, {})
			same(lines(cases.readLiteral(s[1])), want, "literal " .. k .. " " .. s[1])
		end
	end,

	-- docs/DECISIONS.md A6: the reader is strict JSON, written for the port
	["org.json's lenient forms, which the original reads, are refused"] = function()
		local lenient = all("lenient")
		check(#lenient == 9, "lenient cases: " .. #lenient)
		for k, s in lenient do
			check(string.sub(s[2], 1, 5) == "keys ", "the original reads lenient text " .. k .. ": " .. s[2])
			local got = cases.readLiteral(s[1])
			check(got == "IOException", "lenient text " .. k .. " is refused: " .. s[1] .. "\n" .. got)
		end
	end,

	["whitespace around and between values"] = function()
		local b = Bundle.read(' \n\r\t{ "a" :\n1 ,\r\n"b":[ 2 ,3 ] }\n')
		check(b:getInt("a") == 1, "a")
		check(table.concat(J.JArray.toList(b:getIntArray("b")), ",") == "2,3", "b")
	end,

	["doubles print as Java 21 prints them"] = function()
		local count = 0
		for _, line in section("doubles") do
			local hex, javaString, jsonString = string.match(line, "^(%x+) (%S+) (%S+)$")
			local hi = tonumber(string.sub(hex :: string, 1, 8), 16) :: number
			local lo = tonumber(string.sub(hex :: string, 9, 16), 16) :: number
			local d = string.unpack("<d", string.pack("<I4I4", lo, hi))
			check(Json.doubleToString(d) == javaString, hex .. ": " .. Json.doubleToString(d) .. " ~= " .. javaString)
			local whole = d == math.floor(d) and math.abs(d) <= 2 ^ 53 and not (d == 0 and 1 / d < 0)
			if not whole then
				check(Json.formatNumber(d) == jsonString, hex .. ": " .. Json.formatNumber(d) .. " ~= " .. jsonString)
			end
			local back = Json.decode(Json.formatNumber(d))
			check(back == d, hex .. " reads back as " .. tostring(back))
			count += 1
		end
		check(count > 300, "doubles checked: " .. count)
	end,

	-- ---------- the port's own rules ----------

	["longs stay exact as boxes, halves and numbers"] = function()
		local b = Class.make(Bundle)
		local big = Long.box(Long.parse("-8123456789012345677"))
		local hi, lo = Long.parse("-6917529027641081857")
		b:put("big", big)
		b:put("halves", hi, lo)
		b:put("small", Long.box(Long.fromNumber(5)))
		b:put("five", 0, 5)
		b:put("seed", 5429503678976)
		b:put("edge", 2 ^ 53)
		b:put("ids", J.JArray.of(big, Long.box(Long.fromNumber(-3)), 7))
		local text = Bundle.write(b)
		local function has(s: string): boolean
			return string.find(text, s, 1, true) ~= nil
		end
		check(has('"big":-8123456789012345677'), "a long beyond 2^53 is digits, as the original writes it: " .. text)
		check(has('"halves":-6917529027641081857'), "given as halves too")
		check(has('"small":5') and has('"five":5'), "a long that fits 2^53 is digits, as the original writes it")
		check(has('"seed":5429503678976'), "a long as a number is digits, as the original writes it")
		check(has('"ids":[-8123456789012345677,-3,7]'), "a long[] of boxes and numbers: " .. text)
		local r = Bundle.read(text)
		check(Long.equals(r:getBoxedLong("big"), big), "a box comes back")
		local h2, l2 = r:getLongHalves("halves")
		check(h2 == hi and l2 == lo, "halves come back")
		check(r:getLong("seed") == 5429503678976 and r:getLong("edge") == 2 ^ 53, "numbers come back")
		check(Long.isBox(r:getBoxedLong("seed")) and r:getLong("small") == 5, "either form reads either way")
		local ids = r:getBoxedLongArray("ids")
		check(ids.length == 3 and Long.equals(ids[0], big), "a long[] of boxes comes back")
		check(Long.toString(Long.unbox(ids[1])) == "-3" and r:getLongArray("ids")[2] == 7, "and as numbers")
		-- longs the original writes as digits beyond 2^53
		local j = Bundle.read('{"big":9007199254740993,"neg":-9007199254740993,"ids":[-8123456789012345677]}')
		check(Long.toString(j:getLongHalves("big")) == "9007199254740993", "read exactly")
		check(Long.toString(Long.unbox(j:getBoxedLong("neg"))) == "-9007199254740993", "negative read exactly")
		check(Long.equals(j:getBoxedLongArray("ids")[0], big), "a long[] read exactly")
		check(j:getInt("big") == 1 and j:getInt("neg") == -1, "getInt keeps the low 32 bits, as Java's does")
		check(r:getInt("big") == 514788531, "getInt of a long the port wrote gives its low 32 bits, as Java's")
		-- saves the port wrote before #28 quoted a long beyond 2^53: still read exactly
		local old = Bundle.read('{"big":"-8123456789012345677","ids":["-8123456789012345677",-3]}')
		check(Long.equals(old:getBoxedLong("big"), big), "an old save's quoted long")
		check(Long.equals(old:getBoxedLongArray("ids")[0], big), "an old save's quoted long[]")
		check(Long.toString(old:getLongHalves("big")) == "-8123456789012345677", "and as halves")
	end,

	["whole floats are written as integers and read back the same"] = function()
		local b = Class.make(Bundle)
		b:put("f", 1.0e7)
		b:put("z", -1 / math.huge)
		local text = Bundle.write(b)
		check(string.find(text, '"f":10000000', 1, true) ~= nil, text)
		check(string.find(text, '"z":-0', 1, true) ~= nil, "negative zero stays a double: " .. text)
		local r = Bundle.read(text)
		check(r:getFloat("f") == 1.0e7, "value")
		check(1 / r:getFloat("z") < 0, "-0 comes back")
	end,

	["non-static inner classes are skipped in collections and not made on restore"] = function()
		cases.withReports(function()
			local list = Class.make(J.ArrayList)
			local inner = Class.make(cases.Inner)
			list:add(inner)
			list:add(Class.make(cases.Thing))
			local b = Class.make(Bundle)
			b:put("list", list)
			b:put("one", inner)
			local r = Bundle.read(Bundle.write(b))
			check(r:getCollection("list"):size() == 1, "the inner object was skipped")
			check(r:getBundle("one"):getString("__className") == "BundleOracle$Inner", "stored when put alone")
			check(r:get("one") == nil, "but not made again")
		end)
	end,

	["a top-level array is wrapped under key"] = function()
		local b = Bundle.read("[1,2,3]")
		check(b:getKeys():toString() == "[key]", "the default key")
		check(table.concat(J.JArray.toList(b:getIntArray(Bundle.DEFAULT_KEY)), ",") == "1,2,3", "the array")
	end,

	["unreadable text reports and throws IOException"] = function()
		local before = cases.reports()
		for _, text in { "", "{", "[1,", "\31\139garbage", '"text"' } do
			local ok, err = pcall(function()
				cases.withReports(function()
					Bundle.read(text)
				end)
			end)
			check(not ok and err == "IOException", "throws IOException for " .. text)
		end
		check(cases.reports() - before == 5, "each one reported")
	end,

	["put refuses what no overload takes"] = function()
		local b = Class.make(Bundle)
		check(not pcall(b.put, b, "f", function() end), "a function")
		check(not pcall(b.put, b, "t", {}), "a plain table")
		local holes = J.JArray.new(2)
		holes[0] = 1
		check(not pcall(b.put, b, "a", holes), "an int[] with holes (forgotten fill)")
		-- Java has no put for these arrays
		local things = J.JArray.of(Class.make(cases.Thing), Class.make(cases.Thing))
		check(not pcall(b.put, b, "a", things), "an array of Bundlables")
		check(not pcall(b.put, b, "a", J.JArray.new2(2, 2, 0)), "an int[][]")
		check(not pcall(b.put, b, "a", J.JArray.of({}, {})), "an array of plain tables")
		check(not pcall(b.put, b, "a", J.JArray.of(1, "x")), "an array of numbers and strings")
		check(not pcall(b.put, b, "a", J.JArray.of(true, cases.Thing)), "an array of booleans and classes")
		check(b:toString() == "{}", "nothing was stored: " .. b:toString())
		b:put("s", J.JArray.of("a", nil))
		check(b:toString() == '{"s":["a",null]}', "a String[] may hold null: " .. b:toString())
		b:put("s", nil)
		check(not b:contains("s"), "put of nil removes the key")
	end,

	["floats are rounded to float as Java's float put rounds them"] = function()
		local b = Class.make(Bundle)
		b:put("x", 0.1)
		b:put("a", J.JArray.of(0.1, 2))
		check(b:toString() == '{"a":[0.10000000149011612,2],"x":0.10000000149011612}', b:toString())
		local before = cases.reports()
		cases.withReports(function()
			b:put("over", 1e300)
		end)
		check(cases.reports() - before == 1 and not b:contains("over"), "beyond the float range: infinite, reported")
	end,

	["remove, contains and getKeys follow the JSON object"] = function()
		local b = Class.make(Bundle)
		b:put("a", 1)
		b:put("b", "x")
		check(b:contains("a") and b:remove("a") and not b:contains("a"), "remove")
		check(not b:remove("a"), "removing twice")
		check(b:getKeys():toString() == "[b]", "keys")
		local n = Bundle.read('{"n":null}')
		check(not n:contains("n") and n:getKeys():size() == 1, "a null member is not contained but is a key")
	end,

	-- ---------- FileUtils over the memory store ----------

	["files are written through a temp file and read back"] = function()
		withStore(function(store)
			local b = Class.make(Bundle)
			b:put("depth", 3)
			FileUtils.bundleToFile("game1/game.dat", b)
			check(FileUtils.fileExists("game1/game.dat"), "file exists")
			check(FileUtils.dirExists("game1"), "its folder exists")
			check(FileUtils.fileLength("game1/game.dat") == #Bundle.write(b), "length in bytes")
			local t1 = store:lastModified("game1/game.dat")
			b:put("depth", 4)
			FileUtils.bundleToFile("game1/game.dat", b)
			check(FileUtils.bundleFromFile("game1/game.dat"):getInt("depth") == 4, "rewritten")
			check(store:lastModified("game1/game.dat") > t1, "newer")
			check(FileUtils.filesInDir("game1"):toString() == "[game.dat]", "no temp file left")
		end)
	end,

	["missing, empty and directory files do not read"] = function()
		withStore(function()
			local function fails(name: string)
				local ok, err = pcall(FileUtils.bundleFromFile, name)
				check(not ok and string.sub(err, 1, 12) == "IOException:", name .. ": " .. tostring(err))
			end
			fails("nothing.dat")
			FileUtils.overwriteFile("empty.dat", 0)
			check(not FileUtils.fileExists("empty.dat"), "an empty file does not count")
			fails("empty.dat")
			FileUtils.bundleToFile("game1/depth1.dat", Class.make(Bundle))
			fails("game1")
			check(FileUtils.fileLength("game1") == 0 and FileUtils.fileLength("nothing.dat") == 0, "lengths")
		end)
	end,

	["deleting files and folders"] = function()
		withStore(function()
			local b = Class.make(Bundle)
			FileUtils.bundleToFile("game1/game.dat", b)
			FileUtils.bundleToFile("game1/depth1.dat", b)
			FileUtils.bundleToFile("game1/depth2.dat", b)
			FileUtils.bundleToFile("game2/game.dat", b)
			check(FileUtils.filesInDir("game1"):toString() == "[depth1.dat, depth2.dat, game.dat]", "listing")
			-- Dungeon.deleteGame
			for _, file in FileUtils.filesInDir("game1") do
				if string.find(file, "depth", 1, true) then
					FileUtils.deleteFile("game1/" .. file)
				end
			end
			FileUtils.overwriteFile("game1/game.dat", 1)
			check(FileUtils.fileLength("game1/game.dat") == 1, "overwritten with one byte")
			check(FileUtils.dirExists("game1") and FileUtils.filesInDir("game1"):size() == 1, "folder kept")
			check(not FileUtils.deleteFile("game1/depth1.dat"), "deleting twice")
			check(not FileUtils.deleteDir("game2/game.dat"), "deleteDir of a file")
			check(FileUtils.deleteDir("game2"), "deleteDir")
			check(not FileUtils.dirExists("game2") and not FileUtils.fileExists("game2/game.dat"), "gone")
			check(FileUtils.filesInDir("game2"):size() == 0, "nothing listed in a missing folder")
			check(FileUtils.filesInDir(""):toString() == "[game1]", "the root")
		end)
	end,

	["interrupted saves are repaired"] = function()
		withStore(function(store)
			local function bundle(v: number): string
				local b = Class.make(Bundle)
				b:put("v", v)
				return Bundle.write(b)
			end
			-- a valid temp newer than its file replaces it
			store:write("game1/game.dat", bundle(1))
			store:write("game1/game.dat.spdtmp", bundle(2))
			-- an older temp is dropped
			store:write("game2/game.dat.spdtmp", bundle(3))
			store:write("game2/game.dat", bundle(4))
			-- a broken temp is dropped
			store:write("game3/game.dat", bundle(5))
			store:write("game3/game.dat.spdtmp", "{broken")
			-- a valid temp replaces a broken file
			store:write("game4/game.dat", "{broken")
			store:write("game4/game.dat.spdtmp", bundle(6))
			-- an empty file is deleted
			store:write("game5/depth1.dat", "")
			check(FileUtils.cleanTempFiles(), "temp files were found")
			local function v(name: string): number
				return FileUtils.bundleFromFile(name):getInt("v")
			end
			check(v("game1/game.dat") == 2 and v("game2/game.dat") == 4, "newer wins")
			check(v("game3/game.dat") == 5 and v("game4/game.dat") == 6, "valid wins")
			for _, dir in { "game1", "game2", "game3", "game4" } do
				check(FileUtils.filesInDir(dir):toString() == "[game.dat]", dir .. " has no temp file")
			end
			check(FileUtils.filesInDir("game5"):size() == 0, "empty file deleted")
			check(not FileUtils.cleanTempFiles(), "nothing left to repair")
		end)
	end,

	["a base path is put in front of every name"] = function()
		local store = FileUtils.MemoryStore.new()
		FileUtils.setDefaultFileProperties(store, "saves/")
		FileUtils.bundleToFile("rankings.dat", Class.make(Bundle))
		check(store:read("saves/rankings.dat") == "{}", "under the base path")
		check(FileUtils.fileExists("rankings.dat"), "found through it")
		FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	end,
}
