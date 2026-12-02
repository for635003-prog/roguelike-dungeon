-- The armor abilities against the original: every line of tests/fixtures/abilities.txt, printed by
-- tools/oracle/AbilitiesOracle.java from the original compiled headless
-- (bash tools/oracle/run-abilities.sh), is rebuilt here from the same calls on the port.
--
--   A        per ability: name, short and full descriptions, icon, talents, prompt, targeting, base
--            cost, chargeUse with 0-4 points of Heroic Energy
--   B        chargeUse and the prompt under the abilities' own modifiers (Double Jump, Double Mark,
--            Shadow Step, a shadow clone up, Remote Beacon)
--   C*       67 activations on a test level under three seeds each: the hero (buffs, time), the class
--            armor's charge, the wands, the chars, new mobs, the level, the log and the next int (with
--            armor on for Body Slam's share of it, Blast Wave with Elemental Power, Wild Magic through
--            cursed wands and with Fire Everything's third shots, Transfusion on an undead)
--   T*       EndureTracker (Shrug It Off, Sustained Retribution, Even the Odds, its save),
--            DeathMarkTracker (Fear the Reaper, Deathly Durability, detachOnDeath, its save),
--            TransmogRat (from each state, Ratsistance, its rolls, save and end; TRM made an ally),
--            NinjaLog, ShadowAlly (Perfect Copy, Shadow Blade, Cloned Armor, speed, interaction, save;
--            TSS its speed by state, distance to the hero and a defended cell; TSW
--            with the hero's weapon of an attack speed not 1 and armor, their enchantments and
--            glyphs proccing through the clone) and WarpBeaconTracker's save
--   W*       WarpBeacon's window: its texts, and each option chosen under two seeds (teleport on the
--            floor, Telefrag, the push, no room, Long-range Warp's cost, the return to another floor,
--            clear, cancel, too little charge)
--
-- What the oracle cannot reach headless, and how it is handled (see its header): there is no scene.
-- Every sprite is the oracle's RecSprite: it draws nothing, logs zap, operate, jump and erase, and a
-- jump lands at once, as the animation ending would. The hero's sprite is not visible, so
-- SpellSprite.show returns before it asks for the scene. A sprite's parent makes a MagicMissile
-- that only keeps its callback, and keeps a Delayer it is given; both sides then run those
-- callbacks, the delayers' onComplete and the plain actors an ability added, one at a time, first
-- made first. CellEmitter is the oracle's stub (an emitter that starts nothing). Ratforcements and
-- Shadow Clone run with a GameScene made without create(), so their new mobs get sprites of their
-- own and become actors, as in the game.
--
-- WarpBeacon's window is a WndOptions, which needs fonts the oracle does not load: there the
-- anonymous class is made without its constructor, holding what activate() hands it, and its
-- onSelect is called; here activate() runs with WndOptions and Image standing in for the call, the
-- window GameScene.show gets is kept and its onSelect called. AttackIndicator.updateState would pick
-- a target with Random.element and make its sprite: on both sides the indicator is one whose
-- candidates list logs and keeps nothing (as GameSceneOracle does).
--
-- Left out on purpose, and why:
-- - Case 63 seed 3: the debuff class a cursed zap's Wand of Corruption picks comes from Java's
--   identity-hash order; the buffs' classes are masked there, their times compared.
-- - ShadowAlly's directing (DirectableAlly) and its warp with Perfect Copy (interact): they need a
--   scene and the hero's input; canInteract is compared.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
noScene.quietCellEmitter(J)
noScene.cellSelector(J)
local Class = J.Class
local Jm = J.Jm

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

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

local rows: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/abilities.txt"), "[^\r\n]+") do
	local w = string.split(line, "\t")
	rows[w[1]] = rows[w[1]] or {}
	table.insert(rows[w[1]], w)
end

local function want(tag: string): { { string } }
	local r = rows[tag]
	check(r ~= nil and #r > 0, "no " .. tag .. " lines in the fixture")
	return r
end

-- Java's "" + v, escaped as the oracle escapes it
local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	local s = tostring(v)
	return (string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"), "\t", "\\t"))
end

local function simple(o: any): string
	if o == nil then
		return "null"
	end
	local c = if rawget(o, "__fullName") ~= nil then o else Class.of(o)
	return (string.match(c.__fullName, "([^%.%$]+)$"))
end

local function sameCol(what: string, got: string, wanted: string)
	if got ~= wanted then
		error(`{what}:\n  port     {got}\n  original {wanted}`, 2)
	end
end

-- compares the port's values with a fixture row from column `from`
local function same(what: string, row: { string }, from: number, got: { any })
	for i = 1, select("#", table.unpack(got)) do
		sameCol(`{what}: column {from + i - 1}`, str(got[i]), row[from + i - 1])
	end
end

local Dungeon = J.Dungeon
local Random = J.Random
local Actor = J.Actor
local Buff = J.Buff

local LOG = {}
local function log(s: string)
	table.insert(LOG, s)
end

J.GLog.update:add(function(text: string): boolean
	log("glog " .. text)
	return false
end)
J.Notes.reset()
J.Badges.loadGlobal()
Dungeon.challenges = 0
Dungeon.depth = 3
Dungeon.branch = 0
-- the oracle's TargetHealthIndicator.instance, Game.instance and Camera.main
J.TargetHealthIndicator.instance = setmetatable({}, J.TargetHealthIndicator)
if J.Game.instance == nil then
	J.Game.instance = setmetatable({}, J.Game)
end
J.Camera.main = Class.make(J.Camera, 0, 0, 100, 100, 1)

-- ---------- the view ----------

local VIEW = J.view("NotAViewClass")

-- what a sprite's parent was handed, in order: missiles' callbacks and delayers
local PENDING: { any } = {}

local function fakeMissile(): any
	return {
		reset = function(_: any, type: number, _from: any, _to: any, cb: any)
			log(`missile {type}` .. (if cb == nil then "" else " cb"))
			if cb ~= nil then
				table.insert(PENDING, cb)
			end
		end,
	}
end

-- the oracle's CaptureGroup
local PARENT: any = setmetatable({
	recycle = function(_: any, cls: any): any
		if cls == J.MagicMissile or Class.isA(cls, J.MagicMissile) then
			return fakeMissile()
		end
		return Class.make(cls)
	end,
	add = function(_: any, g: any): any
		if Class.isA(g, J.Delayer) then
			log("delayer")
			table.insert(PENDING, g)
		end
		return g
	end,
}, {
	__index = function(_, _k)
		return function()
			return VIEW
		end
	end,
})

-- the oracle's RecSprite
local function fakeSprite(ch: any, visible: boolean): any
	local s: any = { parent = PARENT, visible = visible, ch = ch }
	local function none(): any
		return VIEW
	end
	for _, m in
		{
			"showStatus",
			"showStatusWithIcon",
			"flash",
			"burst",
			"die",
			"place",
			"idle",
			"move",
			"turnTo",
			"interruptMotion",
			"showAlert",
			"hideAlert",
			"showLost",
			"hideLost",
			"showInvestigate",
			"hideInvestigate",
			"add",
			"remove",
			"aura",
			"clearAura",
			"bloodBurstA",
			"attack",
			"emitter",
			"centerEmitter",
			"bottomEmitter",
			"spriteBurst",
			"kill",
			"destroy",
			"resetColor",
			"hardlight",
			"tint",
			"processStateRemoval",
			"link",
			"updateArmor",
		}
	do
		s[m] = none
	end
	s.looping = function(): boolean
		return false
	end
	-- alpha(a) draws nothing; alpha() reads Visual's, which nothing here changed
	s.alpha = function(_: any, a: number?): any
		return if a == nil then 1 else VIEW
	end
	s.center = function(): any
		return Class.make(J.PointF)
	end
	s.destinationCenter = s.center
	s.zap = function(_: any, cell: number)
		log(`zap {cell}`)
	end
	s.operate = function(_: any, cell: number)
		log(`operate {cell}`)
	end
	s.jump = function(_: any, from: number, to: number, callback: () -> ())
		log(`jump {from}>{to}`)
		callback()
	end
	s.killAndErase = function()
		log("erase")
	end
	return s
end

local function itemSprite(): any
	return {
		drop = function(_: any, from: number?)
			if from == nil then
				log("sprite drop")
			else
				log("sprite drop " .. from)
			end
		end,
	}
end

-- ---------- the test level ----------

local M = want("M")[1]
local W, H = tonumber(M[2]) :: number, tonumber(M[3]) :: number
local MAP = {}
for t in string.gmatch(M[4], "[^,]+") do
	table.insert(MAP, tonumber(t) :: number)
end

local function cell(x: number, y: number): number
	return x + y * W
end

local function xy(s: string): number
	if s == "null" then
		return -1
	end
	local p = string.split(s, ",")
	return cell(tonumber(p[1]) :: number, tonumber(p[2]) :: number)
end

local HERO_POS = cell(2, 4)

-- the oracle's makeLevel(): every cell seen and visited; kills and badges count from nothing
local function makeLevel(): any
	J.Statistics.reset()
	J.Badges.reset()
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv.customTiles = Class.make(J.ArrayList)
	lv.customTerrain = Class.make(J.ArrayList)
	lv.customWalls = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i, t in MAP do
		lv.map[i - 1] = t
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	local room = Class.make(J.EmptyRoom)
	room:set(0, 0, W - 1, H - 1)
	lv._rooms = Class.make(J.ArrayList)
	lv._rooms:add(room)
	for i = 0, lv:length() - 1 do
		lv.heroFOV[i] = true
		lv.visited[i] = true
	end
	lv.drop = function(_: any, item: any, at: number): any
		log(`drop {simple(item)}x{item:quantity()} {at}`)
		local heap = Class.make(J.Heap)
		heap.sprite = itemSprite()
		return heap
	end
	Dungeon.level = lv
	return lv
end

local function heroOnLevel(cls: string, talents: string, pos: number): any
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass[cls]
	Dungeon.hero = h
	h.talents:clear()
	local tier = Class.make(J.LinkedHashMap)
	if talents ~= "-" then
		for _, t in string.split(talents, ",") do
			local p = string.split(t, "=")
			tier:put(J.Talent[p[1]], tonumber(p[2]) :: number)
		end
	end
	h.talents:add(tier)
	h.pos = pos
	h.sprite = fakeSprite(h, false)
	h.fieldOfView = J.JArray.new(Dungeon.level:length(), true)
	Actor.add(h)
	J.Item.curUser = h
	return h
end

-- the oracle's mob specs "pos:HP:HT:flags" (E rat, A ally, N snake, B Goo, T TransmogRat of a snake,
-- W ward, U wraith (undead), H hunting)
local function placeMobs(specs: string): { any }
	local out = {}
	if specs == "-" then
		return out
	end
	for _, spec in string.split(specs, ",") do
		local p = string.split(spec, ":")
		local f = p[4]
		local function has(c: string): boolean
			return string.find(f, c, 1, true) ~= nil
		end
		local m
		if has("W") then
			m = Class.make(J.WandOfWarding.Ward)
		elseif has("N") then
			m = Class.make(J.Snake)
		elseif has("B") then
			m = Class.make(J.Goo)
		elseif has("U") then
			m = Class.make(J.Wraith)
		elseif has("T") then
			local s = Class.make(J.Snake)
			s.pos = tonumber(p[1]) :: number
			m = Class.make(J.Ratmogrify.TransmogRat)
			m:setup(s)
		else
			m = Class.make(J.Rat)
		end
		m.pos = tonumber(p[1]) :: number
		m.HT = tonumber(p[3]) :: number
		m.HP = tonumber(p[2]) :: number
		if has("A") then
			m.alignment = J.Char.Alignment.ALLY
		end
		if has("H") then
			m.state = m.HUNTING
		end
		m.sprite = fakeSprite(m, true)
		Dungeon.level.mobs:add(m)
		Actor.add(m)
		table.insert(out, m)
	end
	return out
end

local function buffsOf(ch: any): string
	local s = {}
	for _, b in ch:buffs() do
		local t = simple(b) .. ":" .. Jm.fstr(b:cooldown())
		if Class.isA(b, J.ShieldBuff) then
			t ..= ":s" .. tostring(b:shielding())
		end
		table.insert(s, t)
	end
	return if #s == 0 then "-" else table.concat(s, ";")
end

local function charLine(ch: any): string
	return `{simple(ch)}@{ch.pos}:{ch.HP}/{ch.HT}:{ch:isAlive()}:{ch.alignment:name()}:{Jm.fstr(ch:cooldown())}:{buffsOf(
		ch
	)}`
end

local function levelState(): string
	local lv = Dungeon.level
	local diff = {}
	for i, t in MAP do
		if lv.map[i - 1] ~= t then
			table.insert(diff, `{i - 1}={lv.map[i - 1]}`)
		end
	end
	local s = table.concat(diff, ",") .. " blobs"
	local blobs = {}
	for _, b in lv.blobs do
		table.insert(blobs, b)
	end
	table.sort(blobs, function(a, b)
		return simple(a) < simple(b)
	end)
	for _, b in blobs do
		s ..= ` {simple(b)}:{b.volume}:`
		for i = 0, b.cur.length - 1 do
			if b.cur[i] > 0 then
				s ..= `{i}={b.cur[i]},`
			end
		end
	end
	s ..= " plants"
	for i = 0, lv:length() - 1 do
		local p = lv.plants:get(i)
		if p ~= nil then
			s ..= ` {i}={simple(p)}`
		end
	end
	s ..= " mapped"
	for i = 0, lv:length() - 1 do
		if lv.mapped[i] then
			s ..= ` {i}`
		end
	end
	return s
end

local function inActors(a: any): boolean
	for _, x in Actor.all() do
		if x == a then
			return true
		end
	end
	return false
end

-- mobs on the level that were not placed (Java's Collections.sort of the lines: by UTF-16 units)
local function extra(chars: { any }): string
	local out = {}
	for _, m in Dungeon.level.mobs do
		if not table.find(chars, m) then
			table.insert(out, `{charLine(m)}:{inActors(m)}`)
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function runPushes(): string
	local pushes = {}
	for _, a in Actor.all() do
		if a.pushStandIn or Class.isA(a, J.Pushing) then
			table.insert(pushes, a)
		end
	end
	table.sort(pushes, function(a, b)
		return a.ch:id() < b.ch:id()
	end)
	local s = {}
	for _, p in pushes do
		table.insert(s, `{simple(p.ch)}@{p.from}>{p.to}`)
		Actor.remove(p)
		if p.callback ~= nil then
			p.callback()
		end
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

-- the oracle's drive(): missiles' callbacks and delayers first made first, then the plain actors
local function drive()
	for _ = 1, 100 do
		if #PENDING > 0 then
			local o = table.remove(PENDING, 1)
			if type(o) == "function" then
				o()
			else
				o:onComplete()
			end
			continue
		end
		local plain = nil
		for _, a in Actor.all() do
			if
				not Class.isA(a, J.Char)
				and not (a.pushStandIn or Class.isA(a, J.Pushing))
				and not Class.isA(a, J.Blob)
				and not Class.isA(a, J.Buff)
				and (plain == nil or a:id() < plain:id())
			then
				plain = a
			end
		end
		if plain == nil then
			return
		end
		log("actor")
		plain:act()
	end
	error("drive never ended")
end

local PKG = "com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities."

local function ability(name: string): any
	return Class.make(J.Item.classFor(PKG .. name))
end

local function talentNames(a: any): string
	local s = {}
	for _, t in a:talents() do
		table.insert(s, t:name())
	end
	return table.concat(s, ",")
end

local tests = {}

tests["A: names, texts, icons, talents, prompts and costs"] = function()
	Actor.clear()
	makeLevel()
	for _, r in want("A") do
		local h = heroOnLevel("WARRIOR", "-", HERO_POS)
		local a = ability(r[2])
		check(not J.isStandIn(Class.of(a)), r[2] .. " is not ported")
		local costs = {}
		for he = 0, 4 do
			h.talents:get(0):put(J.Talent.HEROIC_ENERGY, he)
			table.insert(costs, Jm.fstr(a:chargeUse(h)))
		end
		same(r[2], r, 3, {
			a:name(),
			a:shortDesc(),
			a:desc(),
			a:icon(),
			talentNames(a),
			a:targetingPrompt(),
			a:useTargeting(),
			Jm.fstr(a.baseChargeUse),
			table.concat(costs, ","),
		})
		Actor.clear()
	end
	Dungeon.hero = nil
end

tests["B: chargeUse and prompts under the abilities' own modifiers"] = function()
	for _, r in want("B") do
		local p = string.split(r[2], " ")
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("WARRIOR", p[2], HERO_POS)
		local function has(c: string): boolean
			return string.find(p[3], c, 1, true) ~= nil
		end
		if has("D") then
			Buff.affect(h, J.HeroicLeap.DoubleJumpTracker, 3)
		end
		if has("M") then
			Buff.affect(h, J.DeathMark.DoubleMarkTracker, Jm.f32(0.01))
		end
		if has("I") then
			h.invisible = 1
		end
		if has("C") then
			local ally = Class.make(J.ShadowClone.ShadowAlly)
			ally.pos = cell(3, 4)
			Actor.add(ally)
		end
		if has("W") then
			Class.make(J.WarpBeacon.WarpBeaconTracker):attachTo(h)
		end
		local a = ability(p[1])
		same(r[2], r, 3, { Jm.fstr(a:chargeUse(h)), a:targetingPrompt(), a:useTargeting() })
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function mobSpecs(s: string): string
	if s == "-" then
		return "-"
	end
	local out = {}
	for _, m in string.split(s, "/") do
		local at = string.find(m, ":", 1, true) :: number
		table.insert(out, `{xy(string.sub(m, 1, at - 1))}:{string.sub(m, at + 1)}`)
	end
	return table.concat(out, ",")
end

-- the oracle's armor(): an identified armor "Mail" of a level, with a glyph ("-" for none)
local function armorOf(name: string, lvl: number, glyph: string): any
	local a = Class.make(J[name .. "Armor"])
	a:level(lvl)
	if glyph ~= "-" then
		a:inscribe(Class.make(J[glyph]))
	end
	a:identify()
	return a
end

-- the oracle's weapon(): an identified melee weapon of a level, with an enchantment ("-" for none)
local function weaponOf(name: string, lvl: number, ench: string): any
	local w = Class.make(J[name])
	w:level(lvl)
	if ench ~= "-" then
		w:enchant(Class.make(J[ench]))
	end
	w:identify()
	return w
end

local function options(h: any, opts: string)
	if opts == "-" then
		return
	end
	for _, o in string.split(opts, ",") do
		if o == "rooted" then
			h.rooted = true
		elseif o == "invis" then
			h.invisible = 1
		elseif o == "dj" then
			Buff.affect(h, J.HeroicLeap.DoubleJumpTracker, 3)
		elseif o == "dm" then
			Buff.affect(h, J.DeathMark.DoubleMarkTracker, Jm.f32(0.01))
		elseif o == "endure" then
			Buff.prolong(h, J.Endure.EndureTracker, 4)
		elseif string.sub(o, 1, 4) == "lvl=" then
			h.lvl = tonumber(string.sub(o, 5)) :: number
		elseif string.sub(o, 1, 4) == "str=" then
			h._STR = tonumber(string.sub(o, 5)) :: number
		elseif string.sub(o, 1, 6) == "armor=" then
			local p = string.split(string.sub(o, 7), ":")
			h.belongings._armor = armorOf(p[1], tonumber(p[2]) :: number, "-")
		elseif string.sub(o, 1, 6) == "staff=" then
			local staff = Class.make(J.MagesStaff, Class.make(J["WandOf" .. string.sub(o, 7)]))
			staff:identify()
			h.belongings._weapon = staff
		elseif string.sub(o, 1, 5) == "wand=" then
			local p = string.split(string.sub(o, 6), ":")
			local w = Class.make(J["WandOf" .. p[1]])
			w:identify()
			w.curCharges = tonumber(p[2]) :: number
			if p[3] == "c" then
				w.cursed = true
			end
			h.belongings.backpack.items:add(w)
		end
	end
end

local function wandsOf(h: any): string
	local s = {}
	for _, w in h.belongings:getAllItems(J.Wand) do
		table.insert(s, `{simple(w)}:{w.curCharges}:{Jm.fstr(w.partialCharge)}`)
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

-- the fixture's lines of one tag by case and seed
local function bySeed(tag: string): { [string]: { { string } } }
	local out = {}
	for _, r in want(tag) do
		local key = r[2] .. " " .. r[3]
		out[key] = out[key] or {}
		table.insert(out[key], r)
	end
	return out
end

-- case 63 seed 3: a cursed zap becomes a Wand of Corruption's, whose debuff class comes from a
-- Class-keyed HashMap that Java walks in identity-hash order (PORTING.md, WandOfCorruption's row);
-- there the buffs' classes are masked and their times compared
local HASH_ORDER = { ["63 3"] = true }

local function maskBuffClasses(line: string): string
	local head, rest = string.match(line, "^([^:]*:[^:]*:[^:]*:[^:]*:[^:]*:)(.*)$")
	if head == nil then
		return line
	end
	return head .. (string.gsub(rest :: string, "%a+:", "?:"))
end

tests["C: activations on a test level under seeds"] = function()
	local ch_, cc, cl = bySeed("CH"), bySeed("CC"), bySeed("CL")
	for _, c in want("C") do
		local id, seed = tonumber(c[2]) :: number, tonumber(c[3]) :: number
		local p = string.split(c[4], " ")
		local key = c[2] .. " " .. c[3]
		local what = `case {id} ({c[4]}) seed {seed}`
		Actor.clear()
		table.clear(LOG)
		table.clear(PENDING)
		makeLevel()
		local down = if string.find(p[7], "scene", 1, true) then noScene.bareScene(J) else nil
		local h = heroOnLevel(p[2], p[3], xy(p[4]))
		options(h, p[7])
		local mobs = mobSpecs(p[6])
		sameCol(what .. ": mobs", mobs, c[5])
		local chars = placeMobs(mobs)
		local armor = Class.make(J.WarriorArmor)
		armor.charge = 100
		local a = ability(p[1])
		h.armorAbility = a
		local t = xy(p[5])
		local target = if t < 0 then nil else t
		Random.pushGenerator(seed * 7777 + id)
		J.Generator.fullReset()
		local ok, err = pcall(function()
			a:activate(armor, h, target)
			drive()
		end)
		local exc = if ok then "-" else tostring(err)
		local pushes = runPushes()
		local hr = ch_[key][1]
		sameCol(what .. ": threw", tostring(exc ~= "-"), tostring(hr[8] ~= "-"))
		if exc ~= "-" then
			error(what .. ": " .. exc)
		end
		sameCol(what .. ": the hero", charLine(h), hr[4])
		same(what, hr, 5, { h.pos, Jm.fstr(armor.charge), wandsOf(h) })
		sameCol(what .. ": pushes", pushes, hr[9])
		for i, ch in chars do
			if HASH_ORDER[key] then
				sameCol(what .. ": char " .. i, maskBuffClasses(charLine(ch)), maskBuffClasses(cc[key][i][4]))
			else
				sameCol(what .. ": char " .. i, charLine(ch), cc[key][i][4])
			end
		end
		local l = cl[key][1]
		sameCol(what .. ": the level", levelState(), l[4])
		sameCol(what .. ": new mobs", extra(chars), l[5])
		sameCol(what .. ": the log", table.concat(LOG, "|"), l[6])
		local nextInt = tostring(Random.Int())
		sameCol(what .. ": next int", nextInt, l[7])
		Random.popGenerator()
		if down then
			down()
		end
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function bundled(obj: any, into: any): any
	local b = Class.make(J.Bundle)
	obj:storeInBundle(b)
	into:restoreFromBundle(b)
	return into
end

tests["TE: EndureTracker with its talents and save"] = function()
	local Endure = J.Endure
	for _, r in want("TE") do
		local tal, near = r[2], tonumber(r[3]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("WARRIOR", tal, HERO_POS)
		if near > 0 then
			placeMobs(`{cell(3, 4)}:20:20:E,{cell(4, 5)}:20:20:E,{cell(6, 4)}:20:20:E`)
		end
		local e = Buff.prolong(h, Endure.EndureTracker, 12)
		local s = {}
		for _, d in { 10, 7, 3, 0.5 } do
			table.insert(s, Jm.fstr(e:adjustDamageTaken(d)) .. ",")
		end
		table.insert(s, `{e.damageBonus} `)
		e:endEnduring()
		table.insert(s, `{e.damageBonus}:{e.hitsLeft}:{e.target ~= nil}:{e:icon()} `)
		local back = bundled(e, Class.make(Endure.EndureTracker))
		table.insert(s, `{back.enduring}:{back.damageBonus}:{back.hitsLeft} `)
		local i = 0
		while i < 5 and e.target ~= nil do
			table.insert(s, Jm.fstr(e:damageFactor(10)) .. ",")
			i += 1
		end
		table.insert(s, `{e.target ~= nil} {Jm.fstr(Class.make(Endure.EndureTracker):damageFactor(4))}`)
		local what = `TE {tal} near {near}`
		sameCol(what, table.concat(s), r[4])
		same(what, r, 5, { e:desc(), table.concat(LOG, "|") })
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TD, TDD: DeathMarkTracker, Fear the Reaper and Deathly Durability"] = function()
	local Tracker = J.DeathMark.DeathMarkTracker
	for id, r in want("TD") do
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("ROGUE", r[2], HERO_POS)
		local chars = placeMobs(
			`{cell(5, 4)}:20:20:E,{cell(6, 4)}:20:20:E,{cell(5, 5)}:20:20:A,{cell(9, 4)}:20:20:E,{cell(6, 7)}:20:20:E`
		)
		Random.pushGenerator(4242 + id - 1)
		J.Generator.fullReset()
		local m = chars[1]
		local t = Buff.affect(m, Tracker, Tracker.DURATION)
		t:setInitialHP(16)
		t:setInitialHP(12)
		local marked = `{m.deathMarked}:{t:icon()}`
		m:damage(25, h)
		local s = {}
		for _, ch in chars do
			table.insert(s, charLine(ch) .. ",")
		end
		local mid = table.concat(s) .. tostring(m.deathMarked)
		if m:buff(Tracker) ~= nil then
			m:buff(Tracker):detach()
		end
		table.clear(s)
		for _, ch in chars do
			table.insert(s, charLine(ch) .. ",")
		end
		local back = bundled(t, Class.make(Tracker))
		same("TD " .. r[2], r, 3, {
			marked,
			mid,
			table.concat(s),
			charLine(h),
			back.initialHP,
			table.concat(LOG, "|"),
			Random.Int(),
		})
		Random.popGenerator()
	end
	for _, r in want("TDD") do
		local dd = tonumber(r[2]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("ROGUE", if dd == 0 then "-" else "DEATHLY_DURABILITY=" .. dd, HERO_POS)
		local m = placeMobs(`{cell(5, 4)}:20:20:E`)[1]
		Random.pushGenerator(99 + dd)
		J.Generator.fullReset()
		local t = Buff.affect(m, Tracker, Tracker.DURATION)
		t:setInitialHP(20)
		m.HP = 0
		m:die(h)
		same("TDD " .. dd, r, 3, { charLine(m), m.deathMarked, charLine(h), table.concat(LOG, "|"), Random.Int() })
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TR, TRB, TRA: TransmogRat"] = function()
	local TransmogRat = J.Ratmogrify.TransmogRat
	local trb = want("TRB")
	for i, r in want("TR") do
		local st = ({ SLEEPING = 0, HUNTING = 1, WANDERING = 2 })[r[2]]
		local rs = tonumber(r[3]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("WARRIOR", if rs == 0 then "-" else "RATSISTANCE=" .. rs, HERO_POS)
		local s = Class.make(J.Snake)
		s.pos = cell(5, 4)
		s.HP = 3
		if st == 1 then
			s.state = s.HUNTING
		elseif st == 2 then
			s.state = s.WANDERING
		end
		local rat = Class.make(TransmogRat)
		rat:setup(s)
		rat.pos = s.pos
		Random.pushGenerator(555 + st * 10 + rs)
		local rolls = {}
		for _ = 1, 6 do
			table.insert(rolls, tostring(rat:damageRoll()))
		end
		for _ = 1, 3 do
			table.insert(rolls, tostring(rat:drRoll()))
		end
		table.insert(rolls, tostring(rat:attackSkill(h)))
		table.insert(rolls, Jm.fstr(rat:attackDelay()))
		local what = `TR {r[2]} {rs}`
		same(what, r, 4, {
			`{rat.HP}/{rat.HT}`,
			rat._defenseSkill,
			rat.EXP,
			rat.maxLvl,
			simple(rat.state),
			rat:name(),
			rat.alignment:name(),
			table.concat(rolls, ","),
			Random.Int(),
		})
		Random.popGenerator()
		local back = bundled(rat, Class.make(TransmogRat))
		local orig = back:getOriginal()
		same(what .. " save", trb[i], 4, {
			back.allied == true,
			back.alignment:name(),
			back._defenseSkill,
			back.EXP,
			simple(orig),
			`{orig.HP}/{orig.HT}`,
			orig.pos,
			simple(back.state),
			Jm.fstr(back.timeLeft),
		})
	end
	for _, r in want("TRA") do
		local up = tonumber(r[2]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		heroOnLevel("WARRIOR", "-", HERO_POS)
		local rat = placeMobs(`{cell(6, 4)}:12:15:T`)[1]
		if up == 1 then
			rat.timeLeft = 0
		end
		Random.pushGenerator(77 + up)
		local res = rat:act()
		same("TRA " .. up, r, 3, {
			res,
			charLine(rat),
			inActors(rat),
			extra({ rat }),
			Jm.fstr(rat.timeLeft),
			table.concat(LOG, "|"),
			Random.Int(),
		})
		Random.popGenerator()
	end
	-- TRM: made an ally (Ratlomacy) or not, then spend(5); the original's enthrallment and the
	-- generator's next draw after its loot roll
	for _, r in want("TRM") do
		local ally = tonumber(r[2]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		heroOnLevel("WARRIOR", "RATLOMACY=1", HERO_POS)
		local rat = placeMobs(`{cell(6, 4)}:12:15:T`)[1]
		rat.pos = cell(7, 4)
		Random.pushGenerator(91)
		if ally == 1 then
			rat:makeAlly()
		end
		local nextInt = Random.Int()
		Random.popGenerator()
		rat:spend(5)
		local back = bundled(rat, Class.make(TransmogRat))
		same("TRM " .. ally, r, 3, {
			rat.allied == true,
			rat.alignment:name(),
			Jm.fstr(rat.timeLeft),
			charLine(rat),
			rat:getOriginal().pos,
			back.allied == true,
			back.alignment:name(),
			Jm.fstr(back.timeLeft),
			buffsOf(rat:getOriginal()),
			rat:getOriginal().alignment:name(),
			nextInt,
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TN: NinjaLog"] = function()
	for _, r in want("TN") do
		local br = tonumber(r[2]) :: number
		Actor.clear()
		makeLevel()
		heroOnLevel("ROGUE", if br == 0 then "-" else "BODY_REPLACEMENT=" .. br, HERO_POS)
		local n = Class.make(J.get("spd/actors/hero/abilities/rogue/SmokeBomb").NinjaLog)
		Random.pushGenerator(31 + br)
		local s = {}
		for _ = 1, 6 do
			table.insert(s, n:drRoll() .. ",")
		end
		same("TN " .. br, r, 3, { `{n.HP}/{n.HT}`, n.alignment:name(), n._defenseSkill, table.concat(s), Random.Int() })
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TS: ShadowAlly by hero level and talents"] = function()
	local ShadowAlly = J.ShadowClone.ShadowAlly
	local clones =
		{ "-", "PERFECT_COPY=1", "PERFECT_COPY=3,SHADOW_BLADE=2,CLONED_ARMOR=2", "SHADOW_BLADE=4,CLONED_ARMOR=4" }
	for _, r in want("TS") do
		local ci = (table.find(clones, r[2]) :: number) - 1
		local lvl = tonumber(r[3]) :: number
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("ROGUE", r[2], HERO_POS)
		h.lvl = lvl
		local a = Class.make(ShadowAlly, lvl)
		a.pos = cell(5, 4)
		a.sprite = fakeSprite(a, true)
		Dungeon.level.mobs:add(a)
		Actor.add(a)
		Random.pushGenerator(1000 + ci * 100 + lvl)
		local s = {}
		for _ = 1, 5 do
			table.insert(s, a:damageRoll() .. ",")
		end
		for _ = 1, 5 do
			table.insert(s, a:drRoll() .. ",")
		end
		local sp = Jm.fstr(a:speed())
		a.state = a.HUNTING
		sp ..= "," .. Jm.fstr(a:speed())
		local inter = `{a:canInteract(h)},{a:attackSkill(h)}`
		a.pos = cell(3, 4)
		inter ..= "," .. tostring(a:canInteract(h))
		local back = bundled(a, Class.make(ShadowAlly))
		same(`TS {r[2]} {lvl}`, r, 4, {
			`{a.HP}/{a.HT}`,
			a._defenseSkill,
			table.concat(s),
			sp,
			inter,
			`{back.HP}/{back.HT}:{back._defenseSkill}`,
			Random.Int(),
		})
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TSS: ShadowAlly's speed by state, distance and a defended cell"] = function()
	local ShadowAlly = J.ShadowClone.ShadowAlly
	for _, r in want("TSS") do
		local d, def = tonumber(r[2]) :: number, tonumber(r[3]) :: number
		Actor.clear()
		makeLevel()
		heroOnLevel("ROGUE", "-", HERO_POS)
		local a = Class.make(ShadowAlly, 1)
		a.pos = HERO_POS + d
		a.sprite = fakeSprite(a, true)
		Dungeon.level.mobs:add(a)
		Actor.add(a)
		if def == 1 then
			a:defendPos(cell(7, 4))
		end
		local wandering = Jm.fstr(a:speed())
		a.state = a.HUNTING
		same(`TSS {d} {def}`, r, 4, { wandering, Jm.fstr(a:speed()) })
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TSW: ShadowAlly with the hero's weapon and armor"] = function()
	local ShadowAlly = J.ShadowClone.ShadowAlly
	local cloneTalents =
		{ "SHADOW_BLADE=4,CLONED_ARMOR=4", "SHADOW_BLADE=2,CLONED_ARMOR=2", "SHADOW_BLADE=1,CLONED_ARMOR=3" }
	local gear = {
		"Gauntlet:0:Blazing:Mail:1:Thorns",
		"Glaive:1:-:Plate:0:Thorns",
		"Scimitar:2:Blazing:Leather:3:-",
		"Sword:0:-:Cloth:0:-",
	}
	for _, r in want("TSW") do
		local ci = (table.find(cloneTalents, r[2]) :: number) - 1
		local gi = (table.find(gear, r[3]) :: number) - 1
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("ROGUE", r[2], HERO_POS)
		h.lvl = 12
		h._STR = 18
		local g = string.split(r[3], ":")
		h.belongings._weapon = weaponOf(g[1], tonumber(g[2]) :: number, g[3])
		h.belongings._armor = armorOf(g[4], tonumber(g[5]) :: number, g[6])
		local a = Class.make(ShadowAlly, 12)
		a.pos = cell(5, 4)
		a.sprite = fakeSprite(a, true)
		Dungeon.level.mobs:add(a)
		Actor.add(a)
		local enemy = placeMobs(`{cell(6, 4)}:60:60:E`)[1]
		Random.pushGenerator(2000 + ci * 10 + gi)
		J.Generator.fullReset()
		local s = { Jm.fstr(h:attackDelay()) .. " " }
		for _ = 1, 5 do
			table.insert(s, a:damageRoll() .. ",")
		end
		table.insert(s, " ")
		for _ = 1, 5 do
			table.insert(s, a:drRoll() .. ",")
		end
		table.insert(s, " ")
		for _ = 1, 4 do
			table.insert(s, a:attackProc(enemy, 10) .. ",")
		end
		table.insert(s, " ")
		for _ = 1, 4 do
			table.insert(s, a:defenseProc(enemy, 10) .. ",")
		end
		same(`TSW {r[2]} {r[3]}`, r, 4, {
			table.concat(s),
			charLine(a),
			charLine(enemy),
			table.concat(LOG, "|"),
			Random.Int(),
		})
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

-- the oracle's freezeAttack(): an AttackIndicator whose candidates list logs and keeps nothing
local function freezeAttack()
	local candidates = Class.make(J.ArrayList)
	candidates.add = function(_: any, m: any): boolean
		log(`attack candidate {m.pos}`)
		return false
	end
	J.AttackIndicator.instance = setmetatable({ candidates = candidates, bg = { visible = false } }, J.AttackIndicator)
end

-- WarpBeacon's window: activate() with a beacon up hands GameScene.show the window; its texts are
-- kept and its onSelect is what the oracle calls on the anonymous WndOptions (made there without its
-- constructor, as fonts are not loaded headless)
local function warpWindow(a: any, armor: any, h: any): any
	local Wnd = { __index = {} }
	local made: any = nil
	local before = { W = rawget(J, "WndOptions"), I = rawget(J, "Image"), show = J.GameScene.show }
	rawset(J, "WndOptions", Wnd)
	rawset(J, "Image", Wnd)
	local okMake, err = pcall(function()
		J.GameScene.show = function(w: any)
			made = w
		end
		local make = Class.make
		Class.make = function(cls: any, ...: any): any
			if cls == Wnd then
				return setmetatable({ args = { ... } }, Wnd)
			end
			return make(cls, ...)
		end
		local ok2, err2 = pcall(function()
			a:activate(armor, h, 0)
		end)
		Class.make = make
		if not ok2 then
			error(err2)
		end
	end)
	rawset(J, "WndOptions", before.W)
	rawset(J, "Image", before.I)
	J.GameScene.show = before.show
	if not okMake then
		error(err)
	end
	check(made ~= nil, "no window was shown")
	return made
end

tests["W: WarpBeacon's window"] = function()
	local WarpBeacon = J.WarpBeacon
	local Tracker = WarpBeacon.WarpBeaconTracker
	local InterlevelScene = J.InterlevelScene
	local wh, wc, wl = bySeed("WH"), bySeed("WC"), bySeed("WL")
	local texts = want("WT")[1]
	for _, c in want("W") do
		local id, seed = tonumber(c[2]) :: number, tonumber(c[3]) :: number
		local p = string.split(c[4], " ")
		local key = c[2] .. " " .. c[3]
		local what = `warp {id} ({c[4]}) seed {seed}`
		Actor.clear()
		table.clear(LOG)
		table.clear(PENDING)
		makeLevel()
		local h = heroOnLevel("MAGE", p[1], HERO_POS)
		local hp = tonumber(p[6]) :: number
		if hp > 0 then
			h.HP = hp
		end
		local mobs = mobSpecs(p[7])
		sameCol(what .. ": mobs", mobs, c[5])
		local chars = placeMobs(mobs)
		local armor = Class.make(J.WarriorArmor)
		armor.charge = tonumber(p[5]) :: number
		local a = Class.make(WarpBeacon)
		h.armorAbility = a
		local t = Class.make(Tracker)
		t.pos, t.depth, t.branch = xy(p[2]), 5, tonumber(p[4]) :: number
		t:attachTo(h)
		local wnd = warpWindow(a, armor, h)
		local args = wnd.args
		same(what .. ": window", texts, 2, { args[2], args[3], args[4], args[5], args[6] })
		t.depth = tonumber(p[3]) :: number
		freezeAttack()
		InterlevelScene.mode = nil
		InterlevelScene.returnDepth, InterlevelScene.returnBranch, InterlevelScene.returnPos = -1, -1, -1
		J.Game.instance.requestedReset = false
		Random.pushGenerator(seed * 3131 + id)
		J.Generator.fullReset()
		local ok, err = pcall(function()
			wnd:onSelect(tonumber(p[8]) :: number)
			drive()
		end)
		local hr = wh[key][1]
		sameCol(what .. ": threw", tostring(not ok), tostring(hr[8] ~= "-"))
		if not ok then
			error(what .. ": " .. tostring(err))
		end
		local pushes = runPushes()
		local mode = if InterlevelScene.mode == nil then "null" else InterlevelScene.mode:name()
		sameCol(what .. ": the hero", charLine(h), hr[4])
		same(what, hr, 5, { h.pos, Jm.fstr(armor.charge), h:buff(Tracker) ~= nil })
		sameCol(what .. ": pushes", pushes, hr[9])
		sameCol(
			what .. ": interlevel",
			`{mode}:{InterlevelScene.returnDepth}:{InterlevelScene.returnBranch}:{InterlevelScene.returnPos}:{J.Game.switchingScene()}`,
			hr[10]
		)
		for i, ch in chars do
			sameCol(what .. ": char " .. i, charLine(ch), wc[key][i][4])
		end
		local l = wl[key][1]
		sameCol(what .. ": new mobs", extra(chars), l[4])
		sameCol(what .. ": the log", table.concat(LOG, "|"), l[5])
		sameCol(what .. ": next int", tostring(Random.Int()), l[6])
		Random.popGenerator()
	end
	J.Game.instance.requestedReset = false
	InterlevelScene.mode = nil
	J.AttackIndicator.instance = nil
	Actor.clear()
	Dungeon.hero = nil
end

tests["TW: WarpBeaconTracker's save"] = function()
	local Tracker = J.WarpBeacon.WarpBeaconTracker
	local w = Class.make(Tracker)
	w.pos, w.depth, w.branch = 53, 7, 1
	local back = bundled(w, Class.make(Tracker))
	same("TW", want("TW")[1], 2, { back.pos, back.depth, back.branch, back.revivePersists })
end

return tests
