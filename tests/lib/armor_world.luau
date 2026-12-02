-- The world of tools/oracle/ArmorOracle.java, rebuilt on the port for tests/spec/armor.spec.luau,
-- glyphs.spec.luau and armor_misc.spec.luau: the fixture (tests/fixtures/armor.txt), the line
-- printers, the 16x16 sewer level, the hero and the characters the glyphs proc between.
--
-- The hero is a new Hero, as the oracle's (a Rogue, 10 strength, no talents, nothing held), with
-- the recording sprite; ItemSpriteSheet and BuffIndicator take the fixture's values while they
-- are not ported.
local fs = require("@lune/fs")
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm

local M = {}
M.J = J
M.Class = Class

function M.check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end
local check = M.check

-- Messages' static initializer asks SPDSettings for the language
do
	local before = rawget(J, "SPDSettings")
	rawset(J, "SPDSettings", {
		language = function()
			return J.Languages.ENGLISH
		end,
	})
	local _ = J.Messages
	rawset(J, "SPDSettings", before)
end

-- ---------- the fixture ----------

local fixture: { string } = {}
for l in string.gmatch(fs.readFile("tests/fixtures/armor.txt"), "[^\r\n]+") do
	table.insert(fixture, l)
end
M.fixture = fixture

function M.words(l: string): { string }
	local out = {}
	for w in string.gmatch(l, "%S+") do
		table.insert(out, w)
	end
	return out
end
local words = M.words

-- the fixture's lines whose tag is one of `tags`, and its EL lines whose second word is one of `els`
function M.want(tags: { string }, els: { string }?): { string }
	local set, elSet = {}, {}
	for _, t in tags do
		set[t] = true
	end
	for _, e in els or {} do
		elSet[e] = true
	end
	local out = {}
	for _, l in fixture do
		local tag, second = string.match(l, "^(%S+) (%S+)")
		if set[tag] or (tag == "EL" and elSet[second]) then
			table.insert(out, l)
		end
	end
	check(#out > 0, "no " .. table.concat(tags, ",") .. " lines in the fixture")
	return out
end

function M.expect(wanted: { string }, got: { string }, what: string)
	local bad = {}
	for i = 1, math.max(#wanted, #got) do
		if wanted[i] ~= got[i] then
			table.insert(bad, `\n got  {got[i]}\n want {wanted[i]}`)
		end
	end
	if #bad > 0 then
		error(`{what}: {#bad} of {#wanted} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 4)), 2)
	end
end

-- Java's "" + v for what the oracle prints
function M.str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	return tostring(v)
end
local str = M.str

function M.line(...: any): string
	local parts = table.pack(...)
	local out = {}
	for i = 1, parts.n do
		out[i] = str(parts[i])
	end
	return table.concat(out, " ")
end
local line = M.line

function M.fb(x: number): number
	return (string.unpack("<i4", string.pack("<f", x)))
end

function M.esc(s: string?): string
	if s == nil then
		return "null"
	end
	return (string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"))
end

M.PKG = "com.shatteredpixel.shatteredpixeldungeon."

function M.cname(cls: any): string
	return (string.gsub(Class.name(cls), "^com%.shatteredpixel%.shatteredpixeldungeon%.", ""))
end

function M.gname(g: any): string
	return if g == nil then "-" else M.cname(Class.of(g))
end

-- a JSON text as a canonical string: keys sorted, numbers as digits, the key `drop` left out
local function canon(v: any, drop: string?): string
	local Json = J.Json
	local t = type(v)
	if t == "string" then
		return string.format("%q", v)
	elseif t == "number" then
		if v == math.floor(v) and math.abs(v) < 2 ^ 53 then
			return string.format("%d", v)
		end
		return Jm.fstr(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif getmetatable(v) == Json.Array then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = canon(v:opt(i), drop)
		end
		return "[" .. table.concat(out, ",") .. "]"
	elseif getmetatable(v) == Json.Object then
		local keys = {}
		for _, k in v:keys() do
			if k ~= drop then
				table.insert(keys, k)
			end
		end
		table.sort(keys)
		local out = {}
		for i, k in keys do
			out[i] = k .. ":" .. canon(v:opt(k), drop)
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

-- every word of a line that is a JSON object, made canonical (`drop` left out)
function M.canonLines(lines: { string }, drop: string?): { string }
	local out = {}
	for i, l in lines do
		local w = words(l)
		for j, x in w do
			if string.sub(x, 1, 1) == "{" then
				-- a save is the rest of the line: it holds no spaces only when it has no text
				local rest = table.concat(w, " ", j)
				local ok, v = pcall(J.Json.decode, rest)
				if ok then
					w = table.move(w, 1, j - 1, 1, {})
					table.insert(w, canon(v, drop))
					break
				end
				w[j] = canon(J.Json.decode(x), drop)
			end
		end
		out[i] = table.concat(w, " ")
	end
	return out
end

function M.bundleOf(v: any): string
	local b = Class.make(J.Bundle)
	b:put(if Class.isA(v, J.Item) then "item" else "b", v)
	return b:toString()
end

function M.joined(list: any): string
	local out = {}
	for _, v in list do
		table.insert(out, str(v))
	end
	return table.concat(out, ",")
end

-- ---------- fake classes, forgotten after the spec ----------

local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end

function M.cleanup()
	for _, cls in made do
		Class.forget(cls)
	end
end

-- ---------- the world ----------

M.LOG = {} :: { string }
local LOG = M.LOG

local ISS: { [string]: number } = {}
-- BuffIndicator's constants; its view statics (refreshHero) do nothing
local BI: { [string]: any } = setmetatable({}, {
	__index = function(_: any, k: any): any
		if type(k) == "string" and string.find(k, "^%l") then
			return function() end
		end
		return nil
	end,
}) :: any
for _, l in fixture do
	local w = words(l)
	if w[1] == "IS" then
		ISS[w[2]] = tonumber(w[3]) :: number
	elseif w[1] == "BI" then
		BI[w[2]] = tonumber(w[3]) :: number
	end
end

-- Java's HeroClass.values() order
M.HERO_CLASSES = { "WARRIOR", "MAGE", "ROGUE", "HUNTRESS", "DUELIST", "CLERIC" }

-- the oracle's RecSprite: records the status texts and hands out new Emitters (Emitter.start draws
-- from Random); Visual's other calls do nothing
function M.fakeSprite(): any
	local s: any = { visible = false, alive = true }
	function s:showStatusWithIcon(_color: any, text: string, _icon: any, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		table.insert(LOG, "status " .. text)
	end
	function s:showStatus(_color: any, text: string, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		table.insert(LOG, "status " .. text)
	end
	function s:emitter(): any
		return Class.make(J.Emitter)
	end
	function s:centerEmitter(): any
		return Class.make(J.Emitter)
	end
	function s:place(cell: number)
		table.insert(LOG, "place " .. str(cell))
	end
	function s:center(): any
		return Class.make(J.PointF)
	end
	return setmetatable(s, {
		__index = function(_: any, k: any): any
			if k == "parent" then
				return nil
			end
			return function() end
		end,
	})
end

local Char = J.Char

-- the oracle's TChar: a Char with a fixed attack and defence skill
local TChar = newClass("fake.TChar", Char)
M.TChar = TChar
function TChar:init(alignment: any)
	Char.init(self)
	self.acc, self.def = 10, 10
	self.alignment = alignment
	self.HP, self.HT = 50, 50
end
function TChar:name(): string
	return "T"
end
function TChar:attackSkill(_target: any): number
	return self.acc
end
function TChar:defenseSkill(_enemy: any): number
	return self.def
end

M.W, M.H = 16, 16
M.HERO_POS, M.A_POS, M.D_POS = 13 + 13 * 16, 2 + 2 * 16, 3 + 2 * 16

local Dungeon = J.Dungeon
M.level = nil :: any
M.hero = nil :: any

-- the oracle's world(): the level, the hero, nothing else acting
function M.world()
	local Actor = J.Actor
	Actor.clear()
	Actor.resetNextID()
	Dungeon.depth = 1
	Dungeon.branch = 0
	Dungeon.challenges = 0
	Dungeon.quickslot = Class.make(J.QuickSlot)
	J.Statistics.reset()
	J.Notes.reset()
	J.Document.unload()
	J.Badges.reset()
	local Terrain = J.Terrain
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(M.W, M.H)
	for i = 0, lv:length() - 1 do
		local x, y = i % M.W, i // M.W
		local wall = x == 0 or y == 0 or x == M.W - 1 or y == M.H - 1
		lv.map[i] = if wall then Terrain.WALL else Terrain.EMPTY
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	for i = 0, lv:length() - 1 do
		lv.heroFOV[i] = true
	end
	M.level = lv
	Dungeon.level = lv
	local hero = Class.make(J.Hero)
	hero.pos = M.HERO_POS
	hero.sprite = M.fakeSprite()
	M.hero = hero
	Dungeon.hero = hero
	Actor.add(hero)
	J.Item.curUser = nil
	J.Item.curItem = nil
	table.clear(LOG)
end

function M.tchar(alignment: any, pos: number): any
	local c = Class.make(TChar, alignment)
	c.pos = pos
	c.sprite = M.fakeSprite()
	J.Actor.add(c)
	return c
end

function M.log(tag: string, out: { string })
	for _, l in LOG do
		table.insert(out, line("EL", tag, M.esc(l)))
	end
	table.clear(LOG)
end

local function fake(name: string, value: any): () -> ()
	local before = rawget(J, name)
	rawset(J, name, value)
	return function()
		rawset(J, name, before)
	end
end

local listener = function(text: string): boolean
	table.insert(LOG, "glog " .. text)
	return false
end

-- runs a test in the world's fakes, and puts everything back after
function M.env(test: () -> ()): () -> ()
	return function()
		local puts = {}
		if not J.has("ItemSpriteSheet") then
			table.insert(puts, fake("ItemSpriteSheet", ISS))
		end
		if not J.has("BuffIndicator") then
			table.insert(puts, fake("BuffIndicator", BI))
		end
		local saved = { hero = Dungeon.hero, level = Dungeon.level, depth = Dungeon.depth }
		J.GLog.update:add(listener)
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		for i = #puts, 1, -1 do
			puts[i]()
		end
		Dungeon.hero, Dungeon.level, Dungeon.depth = saved.hero, saved.level, saved.depth
		J.Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

return M
