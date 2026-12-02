-- Runs the pure-logic tests in Lune: `lune run tests/run`. Every tests/spec/*.spec.luau returns a
-- table of name -> function, and may define `__cleanup`, run after all its tests.
--
-- Each spec file runs in its own Lune process (`lune run tests/run --one <file>`): specs from
-- different packages fake classes in J and in the class registry, and a module first loaded while a
-- fake stood in for its superclass keeps that fake for good. A process per file keeps every spec on
-- the real classes, whatever ran before it.
local fs = require("@lune/fs")
local process = require("@lune/process")

-- A day with no holiday: utils/Holiday reads the device's date (java/GregorianCalendar's clock),
-- and the oracles pin Holiday to NONE, so no spec depends on the day it runs. A spec that wants
-- another day sets the clock or Holiday's cache itself.
local NO_HOLIDAY = 1794744000 -- 2026-11-15 12:00 UTC: mid-November in every time zone

local function runOne(file: string): (number, number)
	local passed, failed = 0, 0
	local J = require("./lib/load").shared("J")
	J.GregorianCalendar.now = function(): number
		return NO_HOLIDAY
	end
	local spec = require("./spec/" .. string.sub(file, 1, -6))
	local cleanup = spec.__cleanup
	local names = {}
	for name in spec do
		if name ~= "__cleanup" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	for _, name in names do
		local ok, err = pcall(spec[name])
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {file} :: {name}\n  {err}`)
		end
	end
	if cleanup then
		local ok, err = pcall(cleanup)
		if not ok then
			failed += 1
			print(`FAIL {file} :: __cleanup\n  {err}`)
		end
	end
	return passed, failed
end

if process.args[1] == "--one" then
	local passed, failed = runOne(process.args[2])
	print(`@@ {passed} {failed}`)
	return
end

local failed, passed = 0, 0
local files = fs.readDir("tests/spec")
table.sort(files)
for _, file in files do
	if string.sub(file, -10) ~= ".spec.luau" then
		continue
	end
	local result = process.exec("lune", { "run", "tests/run", "--one", file })
	local counted = false
	for line in string.gmatch(result.stdout, "[^\r\n]+") do
		local p, f = string.match(line, "^@@ (%d+) (%d+)$")
		if p then
			passed += tonumber(p) :: number
			failed += tonumber(f) :: number
			counted = true
		else
			print(line)
		end
	end
	if not counted then
		-- the spec file itself failed to load or crashed
		failed += 1
		print(`FAIL {file} :: did not finish (exit {result.code})\n  {result.stderr}`)
	end
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
