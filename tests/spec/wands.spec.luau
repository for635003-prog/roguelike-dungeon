-- The wands against the original: every line of tests/fixtures/wands.txt, printed by
-- tools/oracle/WandsOracle.java from the original compiled headless (bash tools/oracle/run-wands.sh),
-- is rebuilt here from the same calls on the port.
--
--   W, WC      all 13 wands at levels 0-3, unidentified and identified: charges, value, status, name,
--              info, min and max, the upgradeStat texts, actions; cursed: value and info
--   WB, WR     the save (compared as JSON), and the save restored under a seed and saved again
--   U, R       upgrade/degrade of cursed wands, and Wand.random(), under seeds, with the next int
--   D          DamageWand.damageRoll by level under seeds, with WandEmpower
--   F          Fireblast's and Regrowth's charges per cast, damage and stats by current charges
--   C, CG      Wand.Charger turn by turn (plain, with Recharging, with a holster's scale factor,
--              magic-immune), and gainCharge through the charger and the wand
--   Z*         38 zaps on a test level under three seeds each (six on wounded rats, where
--              Corruption's HP-ratio square decides, or its debuff chance is drawn): the
--              Ballistica, tryToZap, the chars, the pushes, the map, blobs, plants, heaps and mobs
--              after, the log and the next int
--   K*         CursedWand's effect draws, and 23 of its effects run on the same level
--   P*         Ward (also right after each upgrade, and a tier-3 ward's heal rolls), Lotus,
--              EarthGuardian, RockArmor, MagicCharge, Dewcatcher and Seedpod
--   H          onHit through a MagesStaff
--   T*         a Mage or Cleric with a subclass and talents: wandProc (Warlock, Sunray), buffedLvl
--              (Desperate Power, ScrollEmpower, Degrade), the Charger with Light Reading, wandUsed
--              (Scholar's Intuition, Excess Charge, Empowered Strike, Lingering Magic, Cleanse,
--              ScrollEmpower, MagicCharge); the branches that reach unported classes are listed there
--
-- What the oracle cannot reach headless, and how it is handled (see its header): there is no scene,
-- so the original's view calls that need one would stop the logic, and some of the view draws from
-- the game's generator (Emitter.start's first delay, Lightning.Arc's bolt). The port's view is the
-- stand-in, which draws nothing. So the oracle gives every sprite a parent group that makes no
-- MagicMissile (fx then throws before the missile is made, and the bolt never arrives), emitters
-- that start nothing, and view stubs for CellEmitter and Lightning (tools/oracle/stubs-wands) that
-- draw nothing. A bolt wand's callback is thus never called and both sides call onZap themselves;
-- a beam wand (disintegration, lightning, prismatic light, transfusion) calls it from fx on both.
-- The fx exception column is the view's and is not compared, and of an onZap exception (a new ward
-- or guardian has no sprite yet) only that there was one. A Pushing (an effect actor) is run by
-- both sides once the zap is done, in the order of its char's id. Heaps dropped on the test level
-- are logged and given a sprite that logs, off the level (Level.drop asks Game.scene()). Actor ids
-- count the actors made before, so they are left out of the RockArmor save.
--
-- Left out on purpose, and why:
-- - WandOfCorruption's debuff class: its tables are HashMaps keyed by Class, which the original
--   iterates in identity-hash order, so a run of the original names a debuff no other run need
--   name. Both sides print MINOR or MAJOR for a debuff from those tables; the draws are compared.
-- - the H line of WandOfMagicMissile: SpellSprite.show throws headless before the charge is given.
-- - the effects of CursedWand that need classes of later packages (Explosion's ConjuredBomb,
--   Geyser, RandomAreaEffect's traps, SinkHole's DelayedPit,
--   InterFloorTeleport's scene switch, RandomTransmogrify, AbortRetryFail, SheepPolymorph's health
--   indicator, LightningBolt's lightning drawn on the user's sprite): their draws are compared (KD),
--   the effects are not run. SummonSheep and SummonMonsters set off a FlockTrap and a
--   SummoningTrap, whose activate() belongs to the traps package (#41): until it lands, those
--   cases stop where the trap does and are not compared. Alarm (positive only:
--   ScrollOfChallenge.ChallengeArena), CurseEquipment (CursingTrap.curse), SummonMonsters
--   (positive only: MirrorImage) and SpawnGoldenMimic (its reward draws armour and rings) need
--   classes of other packages in that mode and are not run.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
-- the oracle's stubs-* CellEmitter (an emitter that starts nothing) and its GameScene cell selector
-- (made without its constructor), for the whole run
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

-- the oracle's Lightning (tools/oracle/stubs-wands/.../Lightning.java), for the whole file: its
-- constructors and its Arc's do nothing, where the original's Arc draws its jitter from the game's
-- generator. Each spec file runs in a process of its own, so nothing else sees it.
do
	local Arc: any = {}
	Arc.__index = Arc
	function Arc:init(_from: any, _to: any) end
	local Lightning: any = { Arc = Arc }
	Lightning.__index = Lightning
	function Lightning:init(_arcs: any, _callback: any) end
	rawset(J, "Lightning", Lightning)
end

-- ---------- the fixture ----------

local rows: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/wands.txt"), "[^\r\n]+") do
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
	return (string.match(c.__fullName, "([^%.]+)$"))
end

-- compares the port's values with a fixture row from column `from`
local function same(what: string, row: { string }, from: number, got: { any })
	for i = 1, select("#", table.unpack(got)) do
		local w = row[from + i - 1]
		local g = str(got[i])
		if g ~= w then
			error(`{what}: column {from + i - 1} is {g}, the original {w}`, 2)
		end
	end
end

-- JSON values as the original's Bundle writes them, compared by value
local function deepEq(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	elseif type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function sameJson(what: string, got: string, wanted: string)
	if not deepEq(serde.decode("json", got), serde.decode("json", wanted)) then
		error(`{what}: the save is\n{got}\nthe original\n{wanted}`, 2)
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
Dungeon.challenges = 0
Dungeon.depth = 3

local function wand(name: string): any
	return Class.make(J[name])
end

local function newHero(): any
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass.WARRIOR
	Dungeon.hero = h
	return h
end

local tests = {}

tests["W: charges, value, status, texts by level, unidentified and identified"] = function()
	newHero()
	local wc = {}
	for _, r in want("WC") do
		wc[r[2] .. r[3]] = r
	end
	for _, r in want("W") do
		local lvl = tonumber(r[3]) :: number
		local w = wand(r[2])
		w:level(lvl)
		if r[4] == "1" then
			w:identify()
		end
		local mn, mx = "-", "-"
		if Class.isA(w, J.DamageWand) then
			mn, mx = tostring(w:min()), tostring(w:max())
		end
		local what = `{r[2]} +{lvl} known={r[4]}`
		same(what, r, 5, {
			w.maxCharges,
			w.curCharges,
			w:initialCharges(),
			w:value(),
			w:status(),
			w:name(),
			w:info(),
			mn,
			mx,
			w:upgradeStat1(lvl),
			w:upgradeStat2(lvl),
			w:upgradeStat3(lvl),
			w:isIdentified(),
			w:actions(Dungeon.hero):size(),
		})
		if r[4] == "1" then
			w.cursed = true
			same(what .. " cursed", wc[r[2] .. r[3]], 4, { w:value(), w:info() })
		end
	end
	Dungeon.hero = nil
end

tests["WB, WR: saves, and a save restored under a seed"] = function()
	newHero()
	local wr = {}
	for _, r in want("WR") do
		wr[r[2] .. r[3]] = r
	end
	for _, r in want("WB") do
		local lvl = tonumber(r[3]) :: number
		local w = wand(r[2])
		w:level(lvl)
		w:identify()
		w.curCharges = math.max(0, w.curCharges - 1)
		w.partialCharge = 0.375
		w.curseInfusionBonus = lvl == 2
		w.cursed = lvl == 2
		w.resinBonus = if lvl == 3 then 2 else 0
		local b = Class.make(J.Bundle)
		b:put("item", w)
		local what = `{r[2]} +{lvl}`
		same(what, r, 4, { w:level(), w.maxCharges, w.curCharges, w:value(), w:name() })
		sameJson(what, b:toString(), r[9])

		local rr = wr[r[2] .. r[3]]
		Random.pushGenerator(lvl * 101 + 7)
		local restored = b:get("item")
		local b2 = Class.make(J.Bundle)
		b2:put("item", restored)
		same(what .. " restored", rr, 4, {
			restored:level(),
			restored.maxCharges,
			restored.curCharges,
			Jm.fstr(restored.partialCharge),
			restored.cursed,
		})
		sameJson(what .. " restored", b2:toString(), rr[9])
		same(what .. " restored: next int", rr, 10, { Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

tests["U, R: upgrades of cursed wands and Wand.random() under seeds"] = function()
	newHero()
	for _, r in want("U") do
		local seed = tonumber(r[2]) :: number
		Random.pushGenerator(seed * 17)
		local w = wand(r[3])
		w:level(seed % 3)
		w.cursed = true
		local s = {}
		for i = 0, 3 do
			if i < 3 then
				w:upgrade()
			else
				w:degrade()
			end
			table.insert(s, `{w:level()},{w.cursed},{w.curCharges},{w.maxCharges}`)
		end
		same(`U {seed}`, r, 4, { table.concat(s, ";"), Random.Int() })
		Random.popGenerator()
	end
	for _, r in want("R") do
		local seed = tonumber(r[2]) :: number
		Random.pushGenerator(seed)
		local w = wand(r[3])
		w:random()
		same(`R {seed}`, r, 4, { w:level(), w.cursed, w.curCharges, w.maxCharges, Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

tests["D: damage rolls by level under seeds, with WandEmpower"] = function()
	for _, r in want("D") do
		local lvl, seed = tonumber(r[3]) :: number, tonumber(r[4]) :: number
		local h = newHero()
		local w = wand(r[2])
		Random.pushGenerator(seed * 1000 + lvl)
		local s = {}
		for _ = 1, 4 do
			table.insert(s, tostring(w:damageRoll(lvl)))
		end
		local out = table.concat(s, ",")
		local emp = Buff.affect(h, J.WandEmpower)
		emp:set(3, 2)
		for _ = 1, 3 do
			local d = w:damageRoll(lvl)
			out ..= `;{d}:{emp.left}:{h:buff(J.WandEmpower) ~= nil}`
		end
		same(`D {r[2]} +{lvl} seed {seed}`, r, 5, { out, Random.Int() })
		Random.popGenerator()
	end
	Dungeon.hero = nil
end

tests["F: charges per cast of Fireblast and Regrowth by current charges"] = function()
	newHero()
	for _, r in want("F") do
		local w = wand(r[2])
		w:level(8)
		w:identify()
		w.curCharges = tonumber(r[3]) :: number
		local mn, mx = "-", "-"
		if Class.isA(w, J.DamageWand) then
			mn, mx = tostring(w:min()), tostring(w:max())
		end
		same(`F {r[2]} {r[3]}`, r, 4, { w:chargesPerCast(), mn, mx, w:statsDesc() })
	end
	Dungeon.hero = nil
end

tests["C, CG: the Charger turn by turn, and gainCharge"] = function()
	local cg = {}
	for _, r in want("CG") do
		cg[r[2] .. r[3] .. r[4]] = r
	end
	local cases, order = {}, {}
	for _, r in want("C") do
		local key = r[2] .. " " .. r[3] .. " " .. r[4]
		if cases[key] == nil then
			cases[key] = {}
			table.insert(order, key)
		end
		table.insert(cases[key], r)
	end
	for _, key in order do
		local steps = cases[key]
		local name, lvl, variant = steps[1][2], tonumber(steps[1][3]) :: number, tonumber(steps[1][4]) :: number
		Actor.clear()
		local h = newHero()
		local w = wand(name)
		w:level(lvl)
		w.curCharges = 0
		if variant == 2 then
			w:charge(h, Jm.f32(0.85))
		else
			w:charge(h)
		end
		if variant == 1 then
			Buff.affect(h, J.Recharging, 6)
		end
		if variant == 3 then
			Buff.affect(h, J.MagicImmune, 5)
		end
		local ch = w.charger
		for _, r in steps do
			ch:act()
			same(`C {key} step {r[5]}`, r, 6, { w.curCharges, Jm.fstr(w.partialCharge), Jm.fstr(ch:cooldown()) })
		end
		w.curCharges = 0
		w.partialCharge = 0
		local s = {}
		for i = 0, 7 do
			if i % 2 == 0 then
				ch:gainCharge(Jm.f32(0.7))
			else
				w:gainCharge(Jm.f32(0.45), i == 7)
			end
			table.insert(s, `{w.curCharges},{Jm.fstr(w.partialCharge)}`)
		end
		same(`CG {key}`, cg[name .. steps[1][3] .. steps[1][4]], 5, { table.concat(s, ";") })
	end
	Actor.clear()
	Dungeon.hero = nil
end

-- ---------- the test level, its sprites and the zaps ----------

local M = want("M")[1]
local W, H, HERO_POS = tonumber(M[2]) :: number, tonumber(M[3]) :: number, tonumber(M[4]) :: number
local MAP = {}
for t in string.gmatch(M[5], "[^,]+") do
	table.insert(MAP, tonumber(t) :: number)
end

local function cell(x: number, y: number): number
	return x + y * W
end

-- the view stand-in: takes every call, draws nothing
local VIEW = J.view("NotAViewClass")

-- the oracle's RecSprite: a CharSprite that draws nothing, with a parent effects go into
local function fakeSprite(): any
	local s: any = { parent = VIEW, visible = true }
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
			"zap",
			"operate",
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
			"killAndErase",
			"aura",
			"clearAura",
			"bloodBurstA",
			"attack",
			"emitter",
			"centerEmitter",
			"bottomEmitter",
			"looping",
			"spriteBurst",
			"jump",
			"kill",
			"destroy",
			"resetColor",
			"hardlight",
			"tint",
			"alpha",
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
	s.center = function(): any
		return Class.make(J.PointF)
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

-- the oracle's makeLevel(): a SewerLevel built from the fixture's map, one EmptyRoom over all of it,
-- every cell seen by the hero; drop() logs and gives a heap, off the level, whose sprite logs
local function makeLevel(): any
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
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

local function heroOnLevel(): any
	local h = newHero()
	h.pos = HERO_POS
	h.sprite = fakeSprite()
	h.fieldOfView = J.JArray.new(Dungeon.level:length(), true)
	Actor.add(h)
	return h
end

-- the oracle's mob specs "pos:HP:HT:flags" (E enemy rat, A allied rat, C chilled, K weakened, W ward)
local function placeMobs(specs: string): { any }
	local out = {}
	if specs == "-" then
		return out
	end
	for _, spec in string.split(specs, ",") do
		local p = string.split(spec, ":")
		local ward = string.find(p[4], "W", 1, true) ~= nil
		local m = Class.make(if ward then J.WandOfWarding.Ward else J.Rat)
		m.pos = tonumber(p[1]) :: number
		m.HT = tonumber(p[3]) :: number
		m.HP = tonumber(p[2]) :: number
		if string.find(p[4], "A", 1, true) then
			m.alignment = J.Char.Alignment.ALLY
		end
		if not ward then
			m.sprite = fakeSprite()
		end
		Dungeon.level.mobs:add(m)
		Actor.add(m)
		if string.find(p[4], "C", 1, true) then
			Buff.affect(m, J.Chill, 5)
		end
		if string.find(p[4], "K", 1, true) then
			Buff.affect(m, J.Weakness, 5)
		end
		table.insert(out, m)
	end
	return out
end

local function buffsOf(ch: any, corruption: boolean): string
	local s = {}
	local minor, major = J.WandOfCorruption.debuffTables()
	for _, b in ch:buffs() do
		local name = simple(b)
		if corruption and not Class.isA(b, J.Corruption) then
			if minor:containsKey(Class.of(b)) then
				name = "MINOR"
			elseif major:containsKey(Class.of(b)) then
				name = "MAJOR"
			end
		end
		local t = name .. ":" .. Jm.fstr(b:cooldown())
		if Class.isA(b, J.ShieldBuff) then
			t ..= ":s" .. tostring(b:shielding())
		end
		if Class.isA(b, J.WandOfLivingEarth.RockArmor) then
			t ..= ":a" .. tostring(b.armor)
		end
		if Class.isA(b, J.Charm) then
			t ..= ":o" .. (if b.object == Dungeon.hero:id() then "hero" else "other")
		end
		table.insert(s, t)
	end
	return if #s == 0 then "-" else table.concat(s, ";")
end

local function charLine(ch: any, corruption: boolean): string
	return `{simple(ch)}@{ch.pos}:{ch.HP}/{ch.HT}:{ch:isAlive()}:{ch.alignment:name()}:{buffsOf(ch, corruption)}`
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
	s ..= " heaps"
	for i = 0, lv:length() - 1 do
		local heap = lv.heaps:get(i)
		if heap ~= nil then
			s ..= ` {i}=`
			for _, it in heap.items do
				s ..= `{simple(it)}x{it:quantity()}/`
			end
		end
	end
	return s
end

local function extraMobs(chars: { any }): string
	local extra = {}
	for _, m in Dungeon.level.mobs do
		if not table.find(chars, m) then
			table.insert(extra, `{simple(m)}@{m.pos}:{m.HP}/{m.HT}`)
		end
	end
	table.sort(extra)
	return table.concat(extra, ",")
end

-- the pushes a zap left, run in the order of their chars' ids, as their animations would end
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
		p.callback()
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

-- the fixture's lines of one tag grouped by the key their first columns give
local function grouped(tag: string, keyCols: number): { [string]: { { string } } }
	local out = {}
	for _, r in want(tag) do
		local key = table.concat({ table.unpack(r, 2, 1 + keyCols) }, " ")
		out[key] = out[key] or {}
		table.insert(out[key], r)
	end
	return out
end

local function sameCol(what: string, got: string, wanted: string)
	if got ~= wanted then
		error(`{what}:\n  port     {got}\n  original {wanted}`, 2)
	end
end

tests["Z: zaps on a test level under seeds"] = function()
	local zb, zp, zc, zl = grouped("ZB", 2), grouped("ZP", 2), grouped("ZC", 2), grouped("ZL", 2)
	for _, z in want("Z") do
		local key = z[2] .. " " .. z[3]
		local what = `zap {z[2]} ({z[4]} +{z[5]}) seed {z[3]}`
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel()
		local chars = placeMobs(z[8])
		local w = wand("WandOf" .. z[4])
		w:level(tonumber(z[5]) :: number)
		w:identify()
		w.curCharges = tonumber(z[6]) :: number
		w:charge(h)
		local target = tonumber(z[7]) :: number
		Random.pushGenerator(tonumber(z[3]) :: number * 7777 + tonumber(z[2]) :: number)
		J.Generator.fullReset()
		for r = 0, tonumber(z[9]) :: number - 1 do
			w:setCurrent(h)
			local Ballistica = J.Ballistica
			local shot = Class.make(Ballistica, h.pos, target, w:collisionProperties(target))
			local ok = w:tryToZap(h, target)
			local called, zapExc = false, "-"
			if ok then
				pcall(w.fx, w, shot, function()
					called = true
					w:onZap(shot)
				end)
				if not called then
					local zok, err = pcall(w.onZap, w, shot)
					if not zok then
						zapExc = tostring(err)
					end
				end
			end
			local want_ = zb[key][r + 1]
			local path = {}
			for _, p in shot.path do
				table.insert(path, tostring(p))
			end
			same(what .. " zap " .. r, want_, 5, { shot.collisionPos, shot.dist, table.concat(path, ","), ok, called })
			-- whether onZap threw (a sprite the new ward or guardian has not got yet): the place differs
			sameCol(
				what .. " zap " .. r .. ": onZap threw (" .. zapExc .. ")",
				tostring(zapExc ~= "-"),
				tostring(want_[11] ~= "-")
			)
			sameCol(what .. " zap " .. r .. ": pushes", runPushes(), zp[key][r + 1][5])
		end
		local corruption = z[4] == "Corruption"
		local lines = zc[key]
		sameCol(what .. ": the hero", charLine(h, corruption), lines[1][4])
		for i, ch in chars do
			sameCol(what .. ": char " .. i, charLine(ch, corruption), lines[i + 1][4])
		end
		local l = zl[key][1]
		sameCol(what .. ": the level", levelState(), l[4])
		sameCol(what .. ": new mobs", extraMobs(chars), l[5])
		sameCol(what .. ": the log", table.concat(LOG, "|"), l[6])
		sameCol(what .. ": next int", tostring(Random.Int()), l[7])
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

-- the oracle's WANDS, in its order
local WANDS = {
	"WandOfMagicMissile",
	"WandOfLightning",
	"WandOfDisintegration",
	"WandOfFireblast",
	"WandOfCorrosion",
	"WandOfBlastWave",
	"WandOfLivingEarth",
	"WandOfFrost",
	"WandOfPrismaticLight",
	"WandOfWarding",
	"WandOfTransfusion",
	"WandOfCorruption",
	"WandOfRegrowth",
}

tests["KD: CursedWand's effect draws under seeds"] = function()
	local CursedWand = J.CursedWand
	local target = cell(5, 4)
	for _, r in want("KD") do
		local seed = tonumber(r[2]) :: number
		Actor.clear()
		makeLevel()
		local h = heroOnLevel()
		if seed % 2 == 0 then
			placeMobs(target .. ":30:30:E")
		end
		local w = wand(WANDS[seed % #WANDS + 1])
		local Ballistica = J.Ballistica
		local bolt = Class.make(Ballistica, h.pos, target, Ballistica.MAGIC_BOLT)
		local positive = seed % 4 == 0
		Random.pushGenerator(seed * 31)
		local a = simple(CursedWand.randomEffect())
		local b = simple(CursedWand.randomValidEffect(w, h, bolt, positive))
		local c = simple(CursedWand.randomValidEffect(nil, h, bolt, positive))
		same(`KD {seed}`, r, 5, { simple(w), a, b, c, Random.Int() })
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

-- effects that need a class of another package in one of the two modes (positive-only marked +)
local NOT_YET = {
	["Alarm+"] = true, -- ScrollOfChallenge.ChallengeArena
	["CurseEquipment"] = true, -- CursingTrap.curse
	["SummonMonsters+"] = true, -- MirrorImage (ScrollOfMirrorImage spawns none before it is ported)
	["SpawnGoldenMimic"] = true, -- the reward: the armours and rings are other packages
}

tests["K: CursedWand's effects on the test level"] = function()
	local kc, kl = grouped("KC", 3), grouped("KL", 3)
	local target = cell(5, 4)
	for _, r in want("K") do
		local name, positive, seed = r[2], r[3] == "1", tonumber(r[4]) :: number
		local key = `{r[2]} {r[3]} {r[4]}`
		local what = `{name} positive={positive} seed {seed}`
		if NOT_YET[name .. (if positive then "+" else "")] then
			continue
		end
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel()
		h.HP = 15
		local chars = placeMobs(`{target}:20:30:E,{cell(6, 5)}:10:10:A`)
		Random.pushGenerator(seed * 4099 + (if positive then 1 else 0))
		J.Generator.fullReset()
		local origin = wand("WandOfMagicMissile")
		origin:level(1)
		origin:setCurrent(h)
		local Ballistica = J.Ballistica
		local bolt = Class.make(Ballistica, h.pos, target, Ballistica.MAGIC_BOLT)
		local effect = Class.make(J.CursedWand[name])
		local ok, ret = pcall(effect.effect, effect, origin, h, bolt, positive)
		if not ok and string.find(tostring(ret), "activate is not ported yet", 1, true) then
			-- the trap it sets off belongs to the traps package (#41): compared once that lands
			Random.popGenerator()
			continue
		end
		sameCol(what .. ": returned (" .. tostring(ret) .. ")", if ok then tostring(ret) else "EXC", r[5])
		local lines = kc[key]
		sameCol(what .. ": the hero", charLine(h, false), lines[1][5])
		for i, ch in chars do
			sameCol(what .. ": char " .. i, charLine(ch, false), lines[i + 1][5])
		end
		local l = kl[key][1]
		sameCol(what .. ": the level", levelState(), l[5])
		sameCol(what .. ": new mobs", extraMobs(chars), l[6])
		sameCol(what .. ": the log", table.concat(LOG, "|"), l[7])
		sameCol(what .. ": next int", tostring(Random.Int()), l[8])
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function bundleOf(o: any): string
	local b = Class.make(J.Bundle)
	b:put("o", o)
	return b:toString()
end

tests["P: Ward, Lotus, EarthGuardian, RockArmor and MagicCharge"] = function()
	Actor.clear()
	makeLevel()
	local h = heroOnLevel()
	local Ward = J.WandOfWarding.Ward
	local pw, pwu = grouped("PW", 1), grouped("PWU", 1)
	for _, lvl in { 0, 2 } do
		local ward = Class.make(Ward)
		for i = 0, 5 do
			local r = pw[tostring(lvl)][i + 1]
			Random.pushGenerator(lvl * 100 + i)
			local s = {}
			for _ = 1, 4 do
				table.insert(s, tostring(ward:drRoll()))
			end
			ward:wandHeal(lvl + 1)
			ward:wandHeal(lvl, Jm.f32(1.7))
			local what = `ward {lvl} step {i}`
			same(what, r, 4, {
				ward.tier,
				ward.HP,
				ward.HT,
				ward.viewDistance,
				ward.totalZaps,
				ward:defenseSkill(nil),
				ward:name(),
				ward:description(),
				table.concat(s, ","),
			})
			sameJson(what, bundleOf(ward), r[13])
			same(what .. ": next int", r, 14, { Random.Int() })
			Random.popGenerator()
			ward.totalZaps = i % 3
			ward:upgrade(lvl + i % 2)
			-- the state upgrade() leaves, before the next step's heals refill it
			same(`ward {lvl} upgrade {i}`, pwu[tostring(lvl)][i + 1], 4, {
				ward.tier,
				ward.HP,
				ward.HT,
				ward.viewDistance,
				ward.totalZaps,
			})
		end
	end

	-- a ward at tier 3 with many zaps taken, healed by IntRange(1, 2) rolls scaled and rounded
	for _, r in want("PWH") do
		local seed = tonumber(r[2]) :: number
		local ward = Class.make(Ward)
		ward:upgrade(0)
		ward:upgrade(0)
		ward.totalZaps = 9
		Random.pushGenerator(seed * 41)
		local s = {}
		for _, f in { 1, Jm.f32(1.7), Jm.f32(0.4), Jm.f32(2.5) } do
			ward:wandHeal(1, f)
			table.insert(s, tostring(ward.totalZaps))
		end
		same(`ward heals seed {seed}`, r, 3, { ward.tier, ward.HP, ward.HT, table.concat(s, ","), Random.Int() })
		Random.popGenerator()
	end

	for _, r in want("PL") do
		local lvl = tonumber(r[2]) :: number
		local lotus = Class.make(J.WandOfRegrowth.Lotus)
		lotus.pos = cell(5, 5)
		lotus:setLevel(lvl)
		same(`lotus {lvl}`, r, 3, {
			lotus.HP,
			lotus.HT,
			Jm.fstr(lotus:seedPreservation()),
			lotus:inRange(cell(7, 5)),
			lotus:inRange(cell(9, 8)),
			lotus:description(),
		})
		sameJson(`lotus {lvl}`, bundleOf(lotus), r[9])
	end

	for _, r in want("PG") do
		local lvl = tonumber(r[2]) :: number
		local g = Class.make(J.WandOfLivingEarth.EarthGuardian)
		local s = ""
		for _, add in { 5, 30, 7 } do
			g:setInfo(h, lvl, add)
			s ..= `{g.HP}/{g.HT}:{g:attackSkill(nil)};`
		end
		g:setInfo(h, lvl + 2, 4)
		s ..= `{g.HP}/{g.HT}`
		Random.pushGenerator(lvl + 55)
		local rolls = ""
		for _ = 1, 5 do
			local d = g:damageRoll()
			rolls ..= `{d}:{g:drRoll()},`
		end
		same(`guardian {lvl}`, r, 3, { s, rolls, g:description() })
		sameJson(`guardian {lvl}`, bundleOf(g), r[6])
		same(`guardian {lvl}: next int`, r, 7, { Random.Int() })
		Random.popGenerator()
	end

	for _, r in want("PR") do
		local lvl = tonumber(r[2]) :: number
		Actor.clear()
		local h2 = heroOnLevel()
		local RockArmor = J.WandOfLivingEarth.RockArmor
		local ra = Buff.affect(h2, RockArmor)
		ra:addArmor(lvl, 6)
		local s = `{ra.armor}:{ra:desc()}:{ra:iconTextDisplay()}:{Jm.fstr(ra:iconFadePercent())};`
		ra:addArmor(lvl, 40)
		s ..= `{ra.armor};`
		for _, dmg in { 7, 4, 9, 20, 3 } do
			local got = ra:absorb(dmg)
			s ..= `{got}:{ra.armor}:{h2:buff(RockArmor) ~= nil};`
		end
		same(`rock armor {lvl}`, r, 3, { s })
		-- an actor's id counts the actors made before it, which differ between the two runs
		local got, wanted = serde.decode("json", bundleOf(ra)), serde.decode("json", r[4])
		got.o.id, wanted.o.id = nil, nil
		check(deepEq(got, wanted), `rock armor {lvl}: the save`)
	end

	Actor.clear()
	h = heroOnLevel()
	local MagicCharge = J.WandOfMagicMissile.MagicCharge
	for _, r in want("PM") do
		local lvl = tonumber(r[2]) :: number
		local w = wand("WandOfFrost")
		w:level(lvl)
		local mc = Buff.prolong(h, MagicCharge, MagicCharge.DURATION)
		mc:setup(w)
		same(`magic charge {lvl}`, r, 3, {
			mc:level(),
			mc:desc(),
			Jm.fstr(mc:iconFadePercent()),
			mc:wandJustApplied() == w,
			mc:wandJustApplied() == nil,
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["PP: Dewcatcher and Seedpod"] = function()
	for _, r in want("PP") do
		local seed = tonumber(r[3]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		heroOnLevel()
		Random.pushGenerator(seed * 313)
		J.Generator.fullReset()
		local plantClass = if r[2] == "WandOfRegrowth$Dewcatcher"
			then J.WandOfRegrowth.Dewcatcher
			else J.WandOfRegrowth.Seedpod
		local p = Class.make(plantClass)
		p.pos = if seed == 4 then cell(7, 4) else cell(5, 5)
		if seed == 3 then
			local gold = Class.make(J.Heap)
			gold.pos = cell(6, 5)
			gold.items:add(Class.make(J.Gold, 5))
			Dungeon.level.heaps:put(gold.pos, gold)
		end
		table.clear(LOG)
		p:activate(nil)
		same(`{r[2]} seed {seed}`, r, 4, { p:name(), p:desc(), table.concat(LOG, "|"), levelState(), Random.Int() })
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["H: onHit through a MagesStaff"] = function()
	for _, r in want("H") do
		local name, lvl, seed = r[2], tonumber(r[3]) :: number, tonumber(r[4]) :: number
		-- SpellSprite.show throws headless before the magic missile's charge is given (see the header)
		if name ~= "MagicMissile" then
			Actor.clear()
			table.clear(LOG)
			local lv = makeLevel()
			local h = heroOnLevel()
			if name == "Regrowth" then
				lv.map[h.pos] = J.Terrain.GRASS
			end
			local d = placeMobs(cell(3, 4) .. ":40:40:E")[1]
			local w = wand("WandOf" .. name)
			w:level(lvl)
			local staff = Class.make(J.MagesStaff, w)
			local other = wand("WandOfFrost")
			other.curCharges = 0
			other:charge(h)
			if name == "Frost" then
				Buff.affect(d, J.Chill, 6)
			elseif name == "BlastWave" then
				Buff.affect(d, J.Paralysis, 3)
			elseif name == "Transfusion" then
				Buff.affect(d, J.Charm, 5).object = h:id()
			elseif name == "Fireblast" then
				Buff.affect(h, J.Burning):reignite(h)
			end
			Random.pushGenerator(seed * 59 + lvl)
			local ok = pcall(w.onHit, w, staff, h, d, 12)
			local what = `onHit {name} +{lvl} seed {seed}`
			sameCol(what .. ": threw", tostring(not ok), tostring(r[5] ~= "-"))
			-- the anonymous FlavourBuff of WandOfFrost.onHit is WandOfFrost$1 in the original
			r[7] = string.gsub(r[7], "WandOfFrost%$1", "FlavourBuff")
			same(what, r, 6, {
				charLine(h, false),
				charLine(d, false),
				other.curCharges,
				Jm.fstr(other.partialCharge),
				table.concat(LOG, "|"),
				Random.Int(),
			})
			Random.popGenerator()
		end
	end
	Actor.clear()
	Dungeon.hero = nil
end

-- ---------- T: the hero's class, subclass and talents ----------

-- the oracle's withTalents(): the class and subclass named, the talents "NAME=points,..." in one tier
local function withTalents(h: any, cls: string, sub: string, talents: string): any
	h.heroClass = J.HeroClass[cls]
	h.subClass = J.HeroSubClass[sub]
	h.talents:clear()
	local tier = Class.make(J.LinkedHashMap)
	if talents ~= "-" then
		for _, t in string.split(talents, ",") do
			local p = string.split(t, "=")
			tier:put(J.Talent[p[1]], tonumber(p[2]) :: number)
		end
	end
	h.talents:add(tier)
	return h
end

-- Left out of T: the branches that reach classes of packages not ported yet. Arcane Vision gives
-- TalismanOfForesight.CharAwareness (artifacts), the Priest's and Searing Light's Illuminated is
-- GuidingLight's (cleric spells), Divine Sense's tracker is DivineSense's, Wild Magic's tracker is
-- WildMagic's, and ShardOfOblivion's passive-ID mode is a trinket's.
tests["TP: wandProc by subclass and talents (Warlock, Sunray) under seeds"] = function()
	for _, r in want("TP") do
		local id, seed = tonumber(r[2]) :: number, tonumber(r[3]) :: number
		local c = string.split(r[4], " ")
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = withTalents(heroOnLevel(), c[1], c[2], c[3])
		local t = if c[6] == "H" then h else placeMobs(`{cell(5, 4)}:20:20:{c[6]}`)[1]
		Random.pushGenerator(seed * 31 + id)
		J.Wand.wandProcStatic(t, tonumber(c[4]) :: number, tonumber(c[5]) :: number)
		local what = `wandProc {r[4]} seed {seed}`
		sameCol(what .. ": the target", charLine(t, false), r[5])
		sameCol(what .. ": the hero", charLine(h, false), r[6])
		sameCol(what .. ": the log", table.concat(LOG, "|"), r[7] or "")
		sameCol(what .. ": next int", tostring(Random.Int()), r[8])
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TB, TC: buffedLvl with Desperate Power, ScrollEmpower, Degrade; Light Reading"] = function()
	for _, r in want("TB") do
		local lvl, desp, cur = tonumber(r[2]) :: number, tonumber(r[3]) :: number, tonumber(r[4]) :: number
		local s = {}
		for flags = 0, 7 do
			Actor.clear()
			local h = withTalents(newHero(), "MAGE", "NONE", if desp > 0 then `DESPERATE_POWER={desp}` else "-")
			local w = wand("WandOfFrost")
			w:level(lvl)
			w:charge(h)
			w.curCharges = cur
			if bit32.band(flags, 1) ~= 0 then
				Buff.affect(h, J.ScrollEmpower):reset(2)
			end
			if bit32.band(flags, 2) ~= 0 then
				Buff.affect(h, J.Degrade, 10)
			end
			if bit32.band(flags, 4) ~= 0 then
				h.belongings.backpack.items:add(w)
			end
			table.insert(s, tostring(w:buffedLvl()))
		end
		same(`buffedLvl {lvl} desperate {desp} charges {cur}`, r, 5, { table.concat(s, ",") })
	end

	for _, r in want("TC") do
		local pts = tonumber(r[3]) :: number
		Actor.clear()
		local h = withTalents(newHero(), r[2], "NONE", if pts > 0 then `LIGHT_READING={pts}` else "-")
		local w = wand("WandOfFrost")
		w:level(2)
		w.curCharges = 0
		w:charge(h)
		local s = {}
		for step = 1, 40 do
			w.charger:act()
			if step % 5 == 0 then
				table.insert(s, `{w.curCharges},{Jm.fstr(w.partialCharge)}`)
			end
		end
		same(`charger {r[2]} light reading {pts}`, r, 4, { table.concat(s, ";") })
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TU: wandUsed by talents, ID, staff, empowerment and magic charge"] = function()
	local Item = J.Item
	for _, r in want("TU") do
		local id, seed = tonumber(r[2]) :: number, tonumber(r[3]) :: number
		local c = string.split(r[4], " ")
		local flags = c[4]
		local function has(f: string): boolean
			return string.find(flags, f, 1, true) ~= nil
		end
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = withTalents(heroOnLevel(), c[1], "NONE", c[2])
		Item.curUser = h
		local w = wand("WandOfFrost")
		w:level(tonumber(c[3]) :: number)
		if not has("U") then
			w:identify()
		end
		w:charge(h)
		w.curCharges = w.maxCharges
		if has("B") then
			h.belongings.backpack.items:add(w)
		end
		if has("E") then
			Buff.affect(h, J.ScrollEmpower):reset(2)
		end
		if has("M") then
			local mm = wand("WandOfMagicMissile")
			mm:level(tonumber(c[3]) :: number + 2)
			local MagicCharge = J.WandOfMagicMissile.MagicCharge
			Buff.prolong(h, MagicCharge, MagicCharge.DURATION):setup(mm)
		end
		Random.pushGenerator(seed * 97 + id)
		local s = {}
		for _ = 1, tonumber(c[5]) :: number do
			if has("N") then
				Buff.affect(h, J.Weakness, 5)
				Buff.affect(h, J.Poison):set(5)
			end
			local ok, err = pcall(w.wandUsed, w)
			local exc = if ok then "-" else tostring(err)
			local toID = `{Jm.fstr(w.usesLeftToID)},{Jm.fstr(w.availableUsesToID)}`
			table.insert(s, `{w.curCharges},{w:isIdentified()},{toID},{exc},{h:buffs():size()}`)
		end
		local what = `wandUsed {r[4]} seed {seed}`
		sameCol(what .. ": uses", table.concat(s, ";"), r[5])
		sameCol(what .. ": the hero", charLine(h, false), r[6])
		sameCol(what .. ": the hero's cooldown", Jm.fstr(h:cooldown()), r[7])
		sameCol(what .. ": the log", table.concat(LOG, "|"), r[8] or "")
		sameCol(what .. ": next int", tostring(Random.Int()), r[9])
		Random.popGenerator()
	end
	Item.curUser = nil
	Actor.clear()
	Dungeon.hero = nil
end

return tests
