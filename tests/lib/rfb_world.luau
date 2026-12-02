-- The world of tools/oracle/RingsFoodBombsOracle.java, rebuilt on the port for
-- tests/spec/rings.spec.luau, food.spec.luau and bombs.spec.luau: the fixture
-- (tests/fixtures/rings_food_bombs.txt), the line printers, the 16x16 sewer level with two inner
-- walls, grass, high grass and embers, the hero and the TChars.
--
-- The hero is a new Hero, as the oracle's (a Rogue, 10 strength, no talents), with the recording
-- sprite. While they are not ported, ItemSpriteSheet and BuffIndicator take the fixture's values,
-- and GameScene and CellEmitter are fakes that do what the original does with no scene up:
-- GameScene.add puts a blob in the actors and a mob on the level, its other statics do nothing;
-- CellEmitter hands out a new Emitter, as the oracle's test double does (Emitter.start draws from
-- Random, so the draws stay the game's), and Lightning is the oracle's double that keeps its arcs
-- and draws nothing.
local fs = require("@lune/fs")
local L = require("./load")
local J = L.shared("J")
local noScene = require("./no_scene")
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
for l in string.gmatch(fs.readFile("tests/fixtures/rings_food_bombs.txt"), "[^\r\n]+") do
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

-- the fixture's lines whose tag is one of `tags`, and its EL lines whose second word starts with
-- one of `els`
function M.want(tags: { string }, els: { string }?): { string }
	local set = {}
	for _, t in tags do
		set[t] = true
	end
	local out = {}
	for _, l in fixture do
		local tag, second = string.match(l, "^(%S+) (%S+)")
		local el = false
		if tag == "EL" then
			for _, e in els or {} do
				if string.sub(second, 1, #e) == e then
					el = true
				end
			end
		end
		if set[tag] or el then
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

function M.oname(o: any): string
	return if o == nil then "-" else M.cname(Class.of(o))
end

-- a JSON text as a canonical string: keys sorted, numbers as digits
local function canon(v: any): string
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
			out[i + 1] = canon(v:opt(i))
		end
		return "[" .. table.concat(out, ",") .. "]"
	elseif getmetatable(v) == Json.Object then
		local keys = {}
		for _, k in v:keys() do
			table.insert(keys, k)
		end
		table.sort(keys)
		local out = {}
		for i, k in keys do
			out[i] = k .. ":" .. canon(v:opt(k))
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

-- every word of a line that starts a JSON object, made canonical with the rest of the line
function M.canonLines(lines: { string }): { string }
	local out = {}
	for i, l in lines do
		local w = words(l)
		for j, x in w do
			if string.sub(x, 1, 1) == "{" then
				local rest = table.concat(w, " ", j)
				local ok, v = pcall(J.Json.decode, rest)
				if ok then
					w = table.move(w, 1, j - 1, 1, {})
					table.insert(w, canon(v))
					break
				end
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

-- Bundle.read of a written bundle
function M.reread(b: any): any
	return J.Bundle.read(b:toString())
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

-- a table whose lowercase keys are functions that do nothing (the view's statics)
local function statics(t: { [string]: any }): any
	return setmetatable(t, {
		__index = function(_: any, k: any): any
			if type(k) == "string" and string.find(k, "^%l") then
				return function() end
			end
			return nil
		end,
	})
end

local ISS: { [string]: any } = {}
local ICONS: { [string]: number } = {}
local BI: { [string]: any } = statics({})
for _, l in fixture do
	local w = words(l)
	if w[1] == "IS" then
		ISS[w[2]] = tonumber(w[3]) :: number
	elseif w[1] == "IC" then
		ICONS[w[2]] = tonumber(w[3]) :: number
	elseif w[1] == "BU" then
		BI[w[2]] = tonumber(w[3]) :: number
	end
end
ISS.Icons = ICONS

-- GameScene with no scene up: add puts a blob in the actors and a mob on the level
local GameScene = statics({
	add = function(x: any)
		if Class.isA(x, J.Blob) then
			J.Actor.add(x)
		elseif Class.isA(x, J.Mob) then
			J.Dungeon.level.mobs:add(x)
		end
	end,
})

-- the oracle's CellEmitter double: a new Emitter for every call
local CellEmitter = {
	floor = function(_cell: number): any
		return Class.make(J.Emitter)
	end,
	get = function(_cell: number): any
		return Class.make(J.Emitter)
	end,
	center = function(_cell: number): any
		return Class.make(J.Emitter)
	end,
	bottom = function(_cell: number): any
		return Class.make(J.Emitter)
	end,
}

-- the oracle's Lightning double (tools/oracle/rfb/Lightning.java): it keeps its arcs and their
-- points and draws nothing, where the original's Arc draws its jitter from the game's generator
local LightningArc: any = {}
LightningArc.__index = LightningArc
function LightningArc:init(from: any, to: any)
	self.start = from
	self.finish = to
end
local Lightning: any = { Arc = LightningArc }
Lightning.__index = Lightning
function Lightning:init(arcs: any, callback: any)
	self.arcs = arcs
	self.callback = callback
end

-- what the trinket EyeOfNewt gives with none held (Level.updateFieldOfView asks, after a blast
-- burns terrain), as tests/spec/consumables.spec.luau has it
local EyeOfNewt = {
	mindVisionRange = function(): number
		return 0
	end,
	visionRangeMultiplier = function(): number
		return 1
	end,
}

-- Sample plays nothing headless (Item.doPickUp calls it directly)
local Sample = { INSTANCE = statics({}) }

-- the oracle's RecSprite: records the status texts, operate and die, hands out new Emitters, and
-- has a parent group that takes what is added to it; Visual's other calls do nothing
function M.fakeSprite(): any
	local s: any = { visible = false, alive = true }
	s.parent = statics({})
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
	function s:operate(cell: number)
		table.insert(LOG, "operate " .. str(cell))
	end
	function s:die()
		table.insert(LOG, "die")
	end
	function s:emitter(): any
		return Class.make(J.Emitter)
	end
	function s:centerEmitter(): any
		return Class.make(J.Emitter)
	end
	function s:center(): any
		return Class.make(J.PointF)
	end
	return setmetatable(s, {
		__index = function(_: any, _k: any): any
			return function() end
		end,
	})
end

local Char = J.Char

-- the oracle's TChar: a Char with 50 HP and a fixed attack and defence skill
local TChar = newClass("fake.TChar", Char)
M.TChar = TChar
function TChar:init(alignment: any)
	Char.init(self)
	self.alignment = alignment
	self.HP, self.HT = 50, 50
end
function TChar:name(): string
	return "T"
end
function TChar:attackSkill(_target: any): number
	return 10
end
function TChar:defenseSkill(_enemy: any): number
	return 10
end
function TChar:prop(p: any)
	self._properties:add(p)
end

M.W, M.H = 16, 16
local W = M.W
M.HERO_POS, M.BLAST = 13 + 13 * W, 7 + 7 * W
M.CHARS = { 7 + 8 * W, 9 + 7 * W, 7 + 11 * W, 5 + 4 * W }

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
		local x, y = i % W, i // W
		local wall = x == 0 or y == 0 or x == W - 1 or y == M.H - 1
		lv.map[i] = if wall then Terrain.WALL else Terrain.EMPTY
	end
	lv.map[5 + 5 * W] = Terrain.WALL
	lv.map[6 + 5 * W] = Terrain.WALL
	lv.map[8 + 8 * W] = Terrain.GRASS
	lv.map[6 + 7 * W] = Terrain.HIGH_GRASS
	lv.map[8 + 6 * W] = Terrain.EMBERS
	lv:buildFlagMaps()
	lv:cleanWalls()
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

-- Dungeon.init's label draws: Scroll, Potion, Ring under seed + 1
function M.gems(seed: number)
	local Random = J.Random
	Random.pushGenerator(seed + 1)
	J.Scroll.initLabels()
	J.Potion.initColors()
	J.Ring.initGems()
	Random.popGenerator()
end

function M.tchar(alignment: any, pos: number): any
	local c = Class.make(TChar, alignment)
	c.pos = pos
	c.sprite = M.fakeSprite()
	J.Actor.add(c)
	return c
end

-- the log since the last call, one EL line each. Badges' announcements (a badge unlocked and the
-- new line after it) are left out, as the oracles leave them out: which badge a case unlocks depends
-- on the cases run before it (badges.spec checks the announcements)
function M.log(tag: string, out: { string })
	local badge = false
	for _, l in LOG do
		if string.sub(l, 1, #"glog @@ Badge unlocked") == "glog @@ Badge unlocked" then
			badge = true
			continue
		end
		if badge and l == "glog \n" then
			badge = false
			continue
		end
		badge = false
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
M.fake = fake

local listener = function(text: string): boolean
	table.insert(LOG, "glog " .. text)
	return false
end

-- runs a test in the world's fakes, and puts everything back after
function M.env(test: () -> ()): () -> ()
	return function()
		local puts = {}
		for name, value in
			{
				ItemSpriteSheet = ISS,
				BuffIndicator = BI,
				GameScene = GameScene,
				CellEmitter = CellEmitter,
				Lightning = Lightning,
				EyeOfNewt = EyeOfNewt,
				Sample = Sample,
			}
		do
			-- CellEmitter and Lightning are the oracle's doubles whether or not the effects are ported
			if name == "CellEmitter" or name == "Lightning" or not J.has(name) or rawget(J, name) == value then
				table.insert(puts, fake(name, value))
			end
		end
		local saved = { hero = Dungeon.hero, level = Dungeon.level, depth = Dungeon.depth }
		-- a game with no scene up, as the oracle's (Level.drop asks whether a GameScene is up)
		local Game = J.Game
		local game = Game.instance
		if game == nil then
			Game.instance = {}
		end
		J.GLog.update:add(listener)
		-- the oracle's cell selector, made without its constructor (Hero.interrupt resets its keys)
		local restoreSelector = noScene.cellSelector(J)
		local ok, err = xpcall(test, debug.traceback)
		restoreSelector()
		J.GLog.update:remove(listener)
		Game.instance = game
		for i = #puts, 1, -1 do
			puts[i]()
		end
		Dungeon.hero, Dungeon.level, Dungeon.depth = saved.hero, saved.level, saved.depth
		Dungeon.challenges = 0
		J.Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

return M
