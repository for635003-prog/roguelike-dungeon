-- The exotic scrolls and spells do on a level what the original's do: every line of
-- tests/fixtures/scrolls_spells_effects.txt, printed by tools/oracle/ScrollsSpellsEffectsOracle.java
-- from the original compiled headless (bash tools/oracle/run-scrolls-spells-effects.sh), is rebuilt
-- here from the same calls on the port.
--
--   R    Foresight, AntiMagic, MysticalEnergy, Dread, PsionicBlast and PrismaticImage read on a test
--        level with no mobs, with rats (an ally, one out of view, a miniboss), with a wounded
--        PrismaticImage and with rats over their HT beside a boss, under two seeds: the hero and mobs with their buffs, AI state and target,
--        the pack, whether the scroll is known, the next int and the log
--   C*   ScrollOfChallenge on floors 3, 5 and 12: the mobs it calls, the arena's cells and turns, its
--        text, turns inside it and outside, extend, its save; setup on arenas with no target
--   D    ScrollOfDivination with nothing, potions, potions and scrolls but one, and everything known,
--        under four seeds: how many of each kind are unknown before and after, and the draws
--   S    ScrollOfSirensSong unknown and known, its targeter on a rat, nothing, an empty cell, an ally
--        and a miniboss
--   P    ScrollOfPassage on nine floors and on a locked one: the scene it asks for
--   T*   PhaseShift on a rat, a miniboss, nothing and a hunting rat under four seeds; TelekineticGrab on a heap, a
--        chest, a rat stuck with darts and nothing; ReclaimTrap reclaiming a toxic trap, setting it
--        off elsewhere and finding no trap
--   B    BeaconOfReturning's return to a free cell, to a cell a rat stands on (three seeds), from
--        another floor, with a second beacon left, from floor 16 back to floors 14, 19 and 20 of
--        either branch, and from a locked level
--   I    CurseInfusion on swords (plain, blazing, already cursed, cursed by an earlier infusion),
--        armour (plain, obfuscation, cursed by an earlier infusion) and a wand, under three seeds
--   M    ScrollOfMetamorphosis.WndMetamorphReplace for tier 1, 2 and 3 talents, for a hero who took
--        another class's talent earlier, for that talent itself and with the scroll identified by
--        use: the options drawn, the scroll detached or not, the next int
--   E    ScrollOfEnchantment's selector on swords, armour (plain and enchanted) and a wand, from a
--        scroll read before and from one identified by this read: the three enchantments or glyphs
--        offered, the scroll detached or not, the next int
--   V    an inventory spell cast through its item selector: Recycle on a potion and CurseInfusion on
--        a sword from stacks of three, MagicalInfusion (its window), a selector whose spell is not
--        curItem, and no item chosen: the hero's time, the pack, the item, the uses counted, the
--        talent draw
--
-- What the original cannot run headless, and how it is handled (see the oracle's header): there is
-- no scene, so CellEmitter is a stub that starts nothing on both sides (tools/oracle/stubs-wands,
-- tests/lib/no_scene.luau), GameScene's cell selector is made without its constructor, the sprites
-- draw nothing (the hero's read() is logged), Game.instance only records the scene asked for, and a
-- main camera is made for ScrollOfTeleportation.appear. ScrollOfDivination's window needs fonts and
-- textures and throws in the original after the identifications; here the window is replaced by one
-- that throws the same way, and the counts and draws before it are compared. Potion.getUnknown and
-- the others are HashSets keyed by Class, which the original walks in identity-hash order: which
-- class each draw names differs from run to run, so only the counts are compared.
--
-- WndMetamorphReplace's setup() needs fonts and throws in the original once the options are drawn
-- (the oracle gives Window a ui camera and a platform with no fonts); here setup() is replaced by
-- one that throws. ScrollOfEnchantment's WndEnchantSelect and WndGlyphSelect are stubs in the oracle
-- (tools/oracle/stubs-enchant) that record what they are given and throw, as the original's throw
-- headless; here they are replaced by the same recorders, and the cancel window and WndUpgrade by
-- ones that throw.
--
-- Not run: UnstableSpell's cast (its scroll is drawn from a HashMap keyed by Class, in identity-hash
-- order, which no run of the original repeats), SummonElemental's cast (not in this oracle), the
-- windows' layout and choices. Badges' announcements are left out of the log on both
-- sides.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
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

local fixture: { [string]: { string } } = {}
for l in string.gmatch(fs.readFile("tests/fixtures/scrolls_spells_effects.txt"), "[^\r\n]+") do
	local tag = string.match(l, "^[^\t]+") :: string
	fixture[tag] = fixture[tag] or {}
	table.insert(fixture[tag], l)
end

local function expect(tag: string, got: { string })
	local wanted = fixture[tag]
	check(wanted ~= nil, "no " .. tag .. " lines in the fixture")
	local bad = {}
	for i = 1, math.max(#wanted, #got) do
		if wanted[i] ~= got[i] then
			table.insert(bad, `{tag} line {i}:\n  want {wanted[i]}\n  got  {got[i]}`)
			if #bad >= 4 then
				break
			end
		end
	end
	check(#bad == 0, table.concat(bad, "\n"))
end

local function esc(v: any): string
	if v == nil then
		return "null"
	end
	local s = if type(v) == "number" then Jm.str(v) else tostring(v)
	s = string.gsub(s, "\\", "\\\\")
	s = string.gsub(s, "\n", "\\n")
	s = string.gsub(s, "\t", "\\t")
	return s
end

local function line(...: any): string
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, esc((select(i, ...))))
	end
	return table.concat(parts, "\t")
end

local function simple(o: any): string
	if o == nil then
		return "null"
	end
	local c = if rawget(o, "__fullName") ~= nil then o else Class.of(o)
	return (string.match(c.__fullName, "([^%.]+)$"))
end

-- ---------- the run ----------

local LOG: { string } = {}
local badge = false

-- Badges' announcements are left out, as the oracle leaves them out
local function log(s: string)
	if string.sub(s, 1, #"glog @@ Badge unlocked") == "glog @@ Badge unlocked" then
		badge = true
		return
	end
	if badge and s == "glog \n" then
		badge = false
		return
	end
	badge = false
	table.insert(LOG, s)
end

local function takeLog(): string
	local s = if #LOG == 0 then "-" else table.concat(LOG, "|")
	table.clear(LOG)
	return s
end

local Dungeon = J.Dungeon
local Actor = J.Actor
local Buff = J.Buff
local Random = J.Random

noScene.quietCellEmitter(J)
noScene.cellSelector(J)
J.GLog.update:add(function(text: string): boolean
	log("glog " .. text)
	return false
end)
J.Notes.reset()
J.Statistics.reset()
J.Badges.loadGlobal()
J.Badges.reset()
Dungeon.challenges = 0
Dungeon.depth = 3
Dungeon.branch = 0
J.Game.instance = setmetatable({ _scene = nil, requestedReset = false }, J.Game)
J.Camera.main = Class.make(J.Camera, 0, 0, 100, 100, 1)

local function labels(seed: number)
	Random.pushGenerator(seed)
	J.Scroll.initLabels()
	J.Potion.initColors()
	J.Ring.initGems()
	Random.popGenerator()
end
labels(5)

-- ---------- sprites that draw nothing ----------

-- the view stand-in: takes every call, draws nothing
local VIEW = J.view("NotAViewClass")

-- the oracle's RecSprite and RecHeroSprite: draw nothing; the hero's read() is logged
local function fakeSprite(): any
	local s: any = { parent = Class.make(J.Group), visible = false }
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
			"spriteBurst",
			"jump",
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
	s.read = function()
		log("read")
	end
	-- ScrollOfTeleportation.appear fades the sprite in with an AlphaTweener, which reads its alpha
	s.alpha = function(): number
		return 0
	end
	s.center = function(): any
		return Class.make(J.PointF)
	end
	s.destinationCenter = s.center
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
		view = function(self: any): any
			return self
		end,
		place = function() end,
		kill = function() end,
	}
end

-- ---------- the test level ----------

local W, H = 12, 9

local function cell(x: number, y: number): number
	return x + y * W
end

local HERO_POS = cell(2, 4)

-- the oracle's TestLevel: a SewerLevel, walls around and at x=8 with a door at y=4, one EmptyRoom
-- over it all, the hero seeing x < 8; drop() logs and gives a heap, off the level, whose sprite logs
local function makeLevel(): any
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(W, H)
	local Terrain = J.Terrain
	for i = 0, lv:length() - 1 do
		local x, y = i % W, i // W
		lv.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 or x == 8 then Terrain.WALL else Terrain.EMPTY
	end
	lv.map[cell(8, 4)] = Terrain.DOOR
	lv:buildFlagMaps()
	lv:cleanWalls()
	local room = Class.make(J.EmptyRoom)
	room:set(0, 0, W - 1, H - 1)
	lv._rooms = Class.make(J.ArrayList)
	lv._rooms:add(room)
	for i = 0, lv:length() - 1 do
		lv.heroFOV[i] = i % W < 8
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

local hero: any = nil

local function heroOnLevel(): any
	Actor.clear()
	makeLevel()
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass.WARRIOR
	Dungeon.hero = h
	h.pos = HERO_POS
	h.sprite = fakeSprite()
	h.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	for i = 0, Dungeon.level:length() - 1 do
		h.fieldOfView[i] = Dungeon.level.heroFOV[i]
	end
	h.belongings.backpack.items:clear()
	Actor.add(h)
	hero = h
	table.clear(LOG)
	badge = false
	return h
end

-- the oracle's mob specs "pos:HP:HT:flags": A allied, M a miniboss, B a boss, H hunting, P a
-- PrismaticImage instead of a rat
local function placeMobs(specs: string): { any }
	local out = {}
	if specs == "-" then
		return out
	end
	for _, spec in string.split(specs, ",") do
		local p = string.split(spec, ":")
		local m = Class.make(if string.find(p[4], "P", 1, true) then J.PrismaticImage else J.Rat)
		m.pos = tonumber(p[1]) :: number
		m.HT = tonumber(p[3]) :: number
		m.HP = tonumber(p[2]) :: number
		if string.find(p[4], "A", 1, true) then
			m.alignment = J.Char.Alignment.ALLY
		end
		if string.find(p[4], "M", 1, true) then
			m._properties:add(J.Char.Property.MINIBOSS)
		end
		if string.find(p[4], "B", 1, true) then
			m._properties:add(J.Char.Property.BOSS)
		end
		if string.find(p[4], "H", 1, true) then
			m.state = m.HUNTING
		end
		m.sprite = fakeSprite()
		Dungeon.level.mobs:add(m)
		Actor.add(m)
		table.insert(out, m)
	end
	return out
end

-- the oracle prints the fields object, left, HP and trap of a buff that has them: ints, but
-- ArtifactRecharge's left and PrismaticGuard's HP are floats
local function buffsOf(ch: any): string
	local s = {}
	for _, b in ch:buffs() do
		local t = simple(b) .. ":" .. Jm.fstr(b:cooldown())
		if b.object ~= nil then
			t ..= ":object" .. (if b.object == hero:id() then "hero" else "other")
		end
		if Class.isA(b, J.ArtifactRecharge) then
			t ..= ":left" .. Jm.fstr(b._left)
		elseif b.left ~= nil then
			t ..= ":left" .. Jm.str(b.left)
		end
		if Class.isA(b, J.PrismaticGuard) then
			t ..= ":HP" .. Jm.fstr(b.HP)
		end
		if b.trap ~= nil then
			t ..= ":trap" .. simple(b.trap)
		end
		if Class.isA(b, J.PrismaticGuard) then
			t ..= ":hp" .. Jm.str(b:maxHP())
		end
		table.insert(s, t)
	end
	return if #s == 0 then "-" else table.concat(s, ";")
end

local function charLine(ch: any): string
	local s = `{simple(ch)}@{ch.pos}:{ch.HP}/{ch.HT}:{ch:isAlive()}:{ch.alignment:name()}:{buffsOf(ch)}`
	if Class.isA(ch, J.Mob) then
		s ..= ":" .. simple(ch.state) .. ":" .. Jm.str(ch.target)
	end
	return s
end

local function chars(mobs: { any }): string
	local s = { charLine(hero) .. ":" .. Jm.fstr(hero:cooldown()) }
	for _, m in mobs do
		table.insert(s, charLine(m))
	end
	return table.concat(s, " ")
end

local function pack(): string
	local s = {}
	for _, i in hero.belongings.backpack.items do
		table.insert(s, simple(i) .. "x" .. i:quantity())
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

local function hold(it: any)
	it:setCurrent(hero)
	hero.belongings.backpack.items:add(it)
end

local tests = {}

-- every test starts from the oracle's labels (seed 5) on floor 3
local function fresh()
	labels(5)
	Dungeon.depth = 3
	Dungeon.branch = 0
end

-- ---------- R ----------

local READS = {
	"ScrollOfForesight",
	"ScrollOfAntiMagic",
	"ScrollOfMysticalEnergy",
	"ScrollOfDread",
	"ScrollOfPsionicBlast",
	"ScrollOfPrismaticImage",
}

local SCENES = {
	"-",
	`{cell(4, 4)}:8:8:,{cell(5, 2)}:8:8:A,{cell(10, 4)}:8:8:,{cell(3, 6)}:20:20:M`,
	`{cell(4, 5)}:10:30:P,{cell(6, 6)}:5:8:`,
	`{cell(4, 4)}:21:10:,{cell(5, 4)}:13:12:,{cell(3, 6)}:53:100:B`,
}

tests["R: the exotic scrolls read on the spot act as the original's on a level"] = function()
	fresh()
	local got = {}
	for _, name in READS do
		for k = 1, #SCENES do
			for seed = 1, 2 do
				heroOnLevel()
				local mobs = placeMobs(SCENES[k])
				local s = Class.make(J[name])
				hold(s)
				Random.pushGenerator(seed)
				local ok, err = pcall(function()
					s:doRead()
				end)
				check(ok, `{name} {k - 1} {seed}: {err}`)
				table.insert(
					got,
					line("R", name, k - 1, seed, "-", chars(mobs), pack(), s:isKnown(), Random.Int(), takeLog())
				)
				Random.popGenerator()
			end
		end
	end
	expect("R", got)
end

-- ---------- C ----------

local function arena(a: any): string
	local ps = {}
	for _, p in a.arenaPositions do
		table.insert(ps, Jm.str(p))
	end
	return (if #ps == 0 then "-" else table.concat(ps, ",")) .. ":" .. Jm.str(a.left)
end

tests["C: ScrollOfChallenge calls the mobs and its arena keeps the original's cells and turns"] = function()
	fresh()
	local Arena = J.ScrollOfChallenge.ChallengeArena
	local got: { [string]: { string } } = { CR = {}, CT = {}, CA = {}, CE = {}, CB = {}, CO = {}, CS = {} }
	for _, depth in { 3, 5, 12 } do
		Dungeon.depth = depth
		heroOnLevel()
		local mobs = placeMobs(SCENES[2])
		local s = Class.make(J.ScrollOfChallenge)
		hold(s)
		Random.pushGenerator(depth)
		s:doRead()
		local a = hero:buff(Arena)
		table.insert(got.CR, line("CR", depth, chars(mobs), arena(a), pack(), Random.Int(), takeLog()))
		Random.popGenerator()
		table.insert(got.CT, line("CT", depth, Jm.fstr(a:iconFadePercent()), a:iconTextDisplay(), a:desc()))
		for t = 0, 2 do
			a:act()
			table.insert(got.CA, line("CA", depth, t, arena(a), hero:buff(Arena) ~= nil, Jm.fstr(a:cooldown())))
		end
		a:extend(Jm.f32(4.6))
		table.insert(got.CE, line("CE", depth, arena(a)))
		local b = Class.make(J.Bundle)
		a:storeInBundle(b)
		local r = Class.make(Arena)
		r:restoreFromBundle(b)
		table.insert(got.CB, line("CB", depth, arena(r)))
		hero.pos = cell(10, 4)
		a:act()
		table.insert(got.CO, line("CO", depth, arena(a), hero:buff(Arena) ~= nil))
		takeLog()
	end
	Dungeon.depth = 3
	heroOnLevel()
	for _, pos in { HERO_POS, cell(1, 1), cell(10, 4), cell(8, 4) } do
		local a = Class.make(Arena)
		a:setup(pos)
		table.insert(got.CS, line("CS", pos, arena(a)))
	end
	for tag, lines in got do
		expect(tag, lines)
	end
end

-- ---------- D ----------

local function unknownCounts(): string
	return `[{J.Potion.getUnknown():size()}, {J.Scroll.getUnknown():size()}, {J.Ring.getUnknown():size()}]`
end

local function each(set: any): { any }
	local out = {}
	for _, v in set do
		table.insert(out, v)
	end
	return out
end

tests["D: ScrollOfDivination identifies as many of each kind with the original's draws"] = function()
	fresh()
	local Divination = J.ScrollOfDivination
	local real = Divination.WndDivination
	-- the original's window throws headless (fonts, textures) once the identifications are made
	local Headless = Class.new("test.WndDivinationHeadless")
	function Headless:init()
		error("WndDivination: no window headless")
	end
	Divination.WndDivination = Headless
	local got = {}
	local ok, err = pcall(function()
		for known = 0, 3 do
			for seed = 1, 4 do
				labels(seed + 20)
				heroOnLevel()
				if known >= 1 then
					for _, p in each(J.Potion.getUnknown()) do
						Class.make(p):setKnown()
					end
				end
				if known >= 2 then
					for _, p in each(J.Scroll.getUnknown()) do
						if p ~= J.ScrollOfUpgrade then
							Class.make(p):setKnown()
						end
					end
				end
				if known >= 3 then
					Class.make(J.ScrollOfUpgrade):setKnown()
					for _, p in each(J.Ring.getUnknown()) do
						Class.make(p):setKnown()
					end
				end
				local before = unknownCounts()
				local s = Class.make(Divination)
				hold(s)
				Random.pushGenerator(seed)
				local wnd = "-"
				local rok, rerr = pcall(function()
					s:doRead()
				end)
				if not rok then
					check(string.find(tostring(rerr), "WndDivination", 1, true) ~= nil, tostring(rerr))
					wnd = "wnd"
				end
				table.insert(
					got,
					line(
						"D",
						known,
						seed,
						wnd,
						before,
						unknownCounts(),
						pack(),
						s:isKnown(),
						Jm.fstr(hero:cooldown()),
						Random.Int(),
						takeLog()
					)
				)
				Random.popGenerator()
			end
		end
	end)
	Divination.WndDivination = real
	labels(5)
	check(ok, tostring(err))
	expect("D", got)
end

-- ---------- S ----------

local SIREN_MOBS = `{cell(4, 4)}:8:8:,{cell(5, 2)}:8:8:,{cell(3, 3)}:8:8:A,{cell(6, 6)}:20:20:M,{cell(10, 4)}:8:8:`

tests["S: ScrollOfSirensSong enthralls, charms and refuses as the original's"] = function()
	fresh()
	local cells = { cell(4, 4), false, cell(6, 2), cell(3, 3), cell(6, 6) }
	local got = {}
	for known = 0, 1 do
		for k = 1, #cells do
			for seed = 1, 2 do
				labels(5)
				heroOnLevel()
				local mobs = placeMobs(SIREN_MOBS)
				local s = Class.make(J.ScrollOfSirensSong)
				if known == 1 then
					s:identify()
				end
				hold(s)
				Random.pushGenerator(seed)
				s:doRead()
				local afterRead = pack() .. ":" .. tostring(s:isKnown())
				local at = cells[k]
				s.targeter:onSelect(if at == false then nil else at)
				table.insert(
					got,
					line("S", known, k - 1, seed, afterRead, chars(mobs), pack(), Random.Int(), takeLog())
				)
				Random.popGenerator()
			end
		end
	end
	labels(5)
	expect("S", got)
end

-- ---------- P ----------

local function interlevel(): string
	local IS = J.InterlevelScene
	return `{IS.mode:name()}:{IS.returnDepth}:{IS.returnBranch}:{IS.returnPos}:{J.Game.instance.requestedReset}:{simple(
		J.Game.sceneClass
	)}`
end

local function resetInterlevel()
	local IS = J.InterlevelScene
	IS.mode = IS.Mode.NONE
	IS.returnDepth = -9
	IS.returnBranch = -9
	IS.returnPos = -9
	J.Game.instance.requestedReset = false
	J.Game.sceneClass = nil
end

tests["P: ScrollOfPassage returns to the original's floor, or fails on a locked one"] = function()
	fresh()
	local got = {}
	for _, depth in { 2, 3, 5, 6, 7, 11, 14, 21, 26, -1 } do
		Dungeon.depth = if depth < 0 then 4 else depth
		heroOnLevel()
		if depth < 0 then
			Dungeon.level.locked = true
		end
		resetInterlevel()
		local s = Class.make(J.ScrollOfPassage)
		hold(s)
		Random.pushGenerator(1)
		s:doRead()
		table.insert(got, line("P", depth, interlevel(), pack(), Jm.fstr(hero:cooldown()), Random.Int(), takeLog()))
		Random.popGenerator()
	end
	Dungeon.depth = 3
	resetInterlevel()
	expect("P", got)
end

-- ---------- T ----------

local function affect(sp: any, target: number)
	local bolt = Class.make(J.Ballistica, hero.pos, target, sp.collisionProperties)
	sp:affectTarget(bolt, hero)
end

local function heapAt(at: number): string
	local h = Dungeon.level.heaps:get(at)
	if h == nil then
		return "-"
	end
	local s = { h.type:name() }
	for _, i in h.items do
		table.insert(s, simple(i) .. "x" .. i:quantity())
	end
	return table.concat(s, ",")
end

tests["T: PhaseShift, TelekineticGrab and ReclaimTrap act on the level as the original's"] = function()
	fresh()
	local got: { [string]: { string } } = { TP = {}, TG = {}, TR = {} }
	local phase = { `{cell(4, 4)}:8:8:`, `{cell(4, 4)}:20:20:M`, "-", `{cell(4, 4)}:8:8:H` }
	for k = 1, #phase do
		for seed = 1, 4 do
			heroOnLevel()
			local mobs = placeMobs(phase[k])
			local sp = Class.make(J.PhaseShift)
			hold(sp)
			Random.pushGenerator(seed)
			affect(sp, cell(4, 4))
			table.insert(got.TP, line("TP", k - 1, seed, chars(mobs), pack(), Random.Int(), takeLog()))
			Random.popGenerator()
		end
	end
	for k = 0, 3 do
		heroOnLevel()
		local mobs = {}
		local at = cell(5, 4)
		if k == 0 or k == 1 then
			local h = Class.make(J.Heap)
			h.pos = at
			if k == 1 then
				h.type = J.Heap.Type.CHEST
			end
			if k == 0 then
				h:drop(Class.make(J.Dart):quantity(3))
			end
			h:drop(Class.make(J.PotionOfHealing))
			h.sprite = itemSprite()
			Dungeon.level.heaps:put(at, h)
		elseif k == 2 then
			mobs = placeMobs(at .. ":8:8:")
			Buff.affect(mobs[1], J.PinCushion):stick(Class.make(J.Dart):quantity(2))
		end
		local sp = Class.make(J.TelekineticGrab)
		hold(sp)
		Random.pushGenerator(1)
		affect(sp, at)
		table.insert(got.TG, line("TG", k, chars(mobs), heapAt(at), pack(), Random.Int(), takeLog()))
		Random.popGenerator()
	end

	heroOnLevel()
	local trap = Class.make(J.ToxicTrap)
	trap.visible = true
	Dungeon.level:setTrap(trap, cell(5, 4))
	Dungeon.level.map[cell(5, 4)] = J.Terrain.TRAP
	local rt = Class.make(J.ReclaimTrap)
	rt:quantity(2)
	hold(rt)
	Random.pushGenerator(1)
	affect(rt, cell(5, 4))
	table.insert(
		got.TR,
		line(
			"TR",
			0,
			chars({}),
			Dungeon.level.map[cell(5, 4)],
			trap.active,
			pack(),
			rt:glowing() ~= nil,
			rt:desc(),
			Random.Int(),
			takeLog()
		)
	)
	affect(rt, cell(4, 6))
	local gas = Dungeon.level.blobs:get(J.ToxicGas)
	local gasText = if gas == nil then "-" else `{gas.volume}:{gas.cur[cell(4, 6)]}`
	table.insert(got.TR, line("TR", 1, chars({}), gasText, pack(), Random.Int(), takeLog()))
	affect(rt, cell(6, 6))
	table.insert(got.TR, line("TR", 2, chars({}), pack(), Random.Int(), takeLog()))
	Random.popGenerator()
	for tag, lines in got do
		expect(tag, lines)
	end
end

-- ---------- B ----------

tests["B: BeaconOfReturning brings the hero back as the original's"] = function()
	fresh()
	local got = {}
	for k = 0, 10 do
		Dungeon.depth = 3
		heroOnLevel()
		resetInterlevel()
		local b = Class.make(J.BeaconOfReturning)
		if k == 5 then
			b:quantity(2)
		end
		hold(b)
		b:setBeacon(hero)
		takeLog()
		hero.pos = cell(6, 6)
		local mobs = if k >= 1 and k <= 3 then placeMobs(HERO_POS .. ":8:8:") else {}
		if k == 4 or k == 10 then
			Dungeon.depth = 4
		end
		if k >= 6 and k <= 9 then
			local t = hero:buff(J.BeaconOfReturning.BeaconTracker)
			t.returnDepth = if k == 8 then 20 elseif k == 9 then 19 else 14
			t.returnBranch = if k == 6 then 0 else 1
			Dungeon.depth = 16
		end
		if k == 10 then
			Dungeon.level.locked = true
		end
		Random.pushGenerator(k)
		b:returnBeacon(hero)
		local actors = {}
		for _, a in Actor.all() do
			if not Class.isA(a, J.Char) then
				table.insert(actors, simple(a) .. ";")
			end
		end
		table.insert(
			got,
			line(
				"B",
				k,
				chars(mobs),
				interlevel(),
				pack(),
				if #actors == 0 then "-" else table.concat(actors),
				Random.Int(),
				takeLog()
			)
		)
		Random.popGenerator()
	end
	Dungeon.depth = 3
	resetInterlevel()
	expect("B", got)
end

-- ---------- I ----------

local function infusionCase(kind: string): any
	if kind == "sword" then
		return Class.make(J.WornShortsword)
	elseif kind == "blazing" then
		local w = Class.make(J.WornShortsword)
		w:enchant(Class.make(J.Blazing))
		return w
	elseif kind == "annoying" then
		local w = Class.make(J.WornShortsword)
		w:enchant(Class.make(J.Annoying))
		w.cursed = true
		return w
	elseif kind == "armor" then
		return Class.make(J.ClothArmor)
	elseif kind == "obfuscation" then
		local a = Class.make(J.ClothArmor)
		a:inscribe(Class.make(J.Obfuscation))
		return a
	elseif kind == "infused" then
		-- cursed by an earlier infusion: the curse is rerolled
		local w = Class.make(J.WornShortsword)
		w:enchant(Class.make(J.Annoying))
		w.cursed = true
		w.curseInfusionBonus = true
		return w
	elseif kind == "infusedarmor" then
		local a = Class.make(J.ClothArmor)
		a:inscribe(Class.make(J.Overgrowth))
		a.cursed = true
		a.curseInfusionBonus = true
		return a
	end
	return Class.make(J.WandOfMagicMissile)
end

local function itemState(it: any): string
	local s = `{simple(it)}:{it.cursed}:{it:level()}`
	if Class.isA(it, J.Weapon) then
		s ..= `:{simple(it.enchantment)}:{it.curseInfusionBonus}`
	end
	if Class.isA(it, J.Armor) then
		s ..= `:{simple(it.glyph)}:{it.curseInfusionBonus}`
	end
	if Class.isA(it, J.Wand) then
		s ..= `:{it.curseInfusionBonus}:{it.maxCharges}:{it.curCharges}`
	end
	return s
end

tests["I: CurseInfusion curses weapons, armour and wands as the original's"] = function()
	fresh()
	local got = {}
	for _, kind in { "sword", "blazing", "annoying", "armor", "obfuscation", "wand", "infused", "infusedarmor" } do
		for seed = 1, 3 do
			heroOnLevel()
			local it = infusionCase(kind)
			local c = Class.make(J.CurseInfusion)
			hold(c)
			Random.pushGenerator(seed)
			c:onItemSelected(it)
			table.insert(got, line("I", kind, seed, itemState(it), Random.Int(), takeLog()))
			Random.popGenerator()
		end
	end
	expect("I", got)
end

-- a class whose constructor throws, as the original's windows throw headless
local function throwing(name: string): any
	local c = Class.new("test." .. name .. "Headless")
	function c:init()
		error(name .. ": no window headless")
	end
	return c
end

local function thrownIn(err: any, name: string): boolean
	return string.find(tostring(err), name, 1, true) ~= nil
end

-- ---------- M ----------

local function options(map: any): string
	local s = {}
	for _, e in map:entrySet() do
		table.insert(s, `{e:getKey():name()}={e:getValue()}`)
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

tests["M: ScrollOfMetamorphosis offers the original's replacement talents"] = function()
	fresh()
	local Metamorph = J.ScrollOfMetamorphosis
	local Replace = Metamorph.WndMetamorphReplace
	local Talent = J.Talent
	local realSetup = Replace.setup
	-- the original's setup() throws headless (fonts) once the options are drawn
	Replace.setup = function()
		error("WndMetamorphReplace: no window headless")
	end
	-- Window's constructor needs a ui camera and a platform with no safe insets, as the oracle sets them
	local PixelScene, Game = J.PixelScene, J.Game
	local realCamera, realPlatform = PixelScene.uiCamera, Game.platform
	PixelScene.uiCamera = Class.make(J.Camera, 0, 0, 100, 100, 1)
	Game.platform = {
		getSafeInsets = function(): any
			return Class.make(J.RectF)
		end,
	}
	local got = {}
	local ok, err = pcall(function()
		for k = 0, 5 do
			for seed = 1, 3 do
				heroOnLevel()
				Talent.initClassTalents(hero)
				local replacing = Talent.VETERANS_INTUITION
				local tier = 1
				if k == 1 or k == 2 or k == 5 then
					hero.talents:get(0):remove(Talent.HEARTY_MEAL)
					hero.talents:get(0):put(Talent.EMPOWERING_MEAL, 0)
				end
				if k == 2 then
					replacing = Talent.EMPOWERING_MEAL
					hero.talents:get(0):put(replacing, 2)
				end
				if k == 3 then
					replacing = Talent.LIQUID_WILLPOWER
					tier = 2
					hero.talents:get(1):put(replacing, 1)
				end
				if k == 4 then
					replacing = Talent.STRONGMAN
					tier = 3
				end
				local s = Class.make(Metamorph)
				hold(s)
				J.Item.curItem = s
				J.Item.curUser = hero
				Metamorph.identifiedByUse = k == 5
				Replace.INSTANCE = nil
				Random.pushGenerator(seed)
				local wnd = "-"
				local rok, rerr = pcall(function()
					Class.make(Replace, replacing, tier)
				end)
				if not rok then
					check(thrownIn(rerr, "WndMetamorphReplace"), tostring(rerr))
					wnd = "wnd"
				end
				local w = Replace.INSTANCE
				local state = if w == nil then "-" else `{w.replacing:name()}:{w.tier}:{options(w.replaceOptions)}`
				table.insert(
					got,
					line("M", k, seed, wnd, state, pack(), Metamorph.identifiedByUse, Random.Int(), takeLog())
				)
				Random.popGenerator()
			end
		end
	end)
	Replace.setup = realSetup
	Replace.INSTANCE = nil
	PixelScene.uiCamera, Game.platform = realCamera, realPlatform
	check(ok, tostring(err))
	expect("M", got)
end

-- ---------- E ----------

tests["E: ScrollOfEnchantment offers the original's enchantments and glyphs"] = function()
	fresh()
	local Enchantment = J.ScrollOfEnchantment
	local real = {
		WndEnchantSelect = Enchantment.WndEnchantSelect,
		WndGlyphSelect = Enchantment.WndGlyphSelect,
		confirmCancelation = Enchantment.confirmCancelation,
	}
	-- the oracle's stub windows record the item and the three choices, then throw
	local recorded: { [string]: string? } = {}
	for _, name in { "WndEnchantSelect", "WndGlyphSelect" } do
		local c = Class.new("test." .. name .. "Recorder")
		function c:init(item: any, a: any, b: any, d: any)
			recorded[name] = table.concat({ simple(item), simple(a), simple(b), simple(d) }, ",")
			error(name .. ": no window headless")
		end
		Enchantment[name] = c
	end
	-- the original's cancel window throws headless in confirmCancelation
	Enchantment.confirmCancelation = function()
		error("ScrollOfEnchantment.confirmCancelation: no window headless")
	end
	local function take(name: string): string
		local v = recorded[name]
		recorded[name] = nil
		return v or "-"
	end
	local got = {}
	local ok, err = pcall(function()
		for _, kind in { "sword", "blazing", "armor", "obfuscation", "wand" } do
			for byUse = 0, 1 do
				for seed = 1, 3 do
					heroOnLevel()
					local it = infusionCase(kind)
					local s = Class.make(Enchantment)
					hold(s)
					J.Item.curItem = s
					J.Item.curUser = hero
					Enchantment.identifiedByUse = byUse == 1
					Random.pushGenerator(seed)
					local wnd = "-"
					local rok, rerr = pcall(function()
						s.itemSelector:onSelect(it)
					end)
					if not rok then
						if thrownIn(rerr, "WndEnchantSelect") then
							wnd = "enchant"
						elseif thrownIn(rerr, "WndGlyphSelect") then
							wnd = "glyph"
						elseif thrownIn(rerr, "ScrollOfEnchantment") then
							wnd = "cancel"
						else
							error(rerr, 0)
						end
					end
					table.insert(
						got,
						line(
							"E",
							kind,
							byUse,
							seed,
							wnd,
							take("WndEnchantSelect"),
							take("WndGlyphSelect"),
							pack(),
							Enchantment.identifiedByUse,
							Random.Int(),
							takeLog()
						)
					)
					Random.popGenerator()
				end
			end
		end
	end)
	for k, v in real do
		Enchantment[k] = v
	end
	Enchantment.identifiedByUse = false
	check(ok, tostring(err))
	expect("E", got)
end

-- ---------- V ----------

tests["V: an inventory spell cast through its selector spends, counts and draws as the original's"] = function()
	fresh()
	local realUpgrade = rawget(J, "WndUpgrade")
	-- MagicalInfusion's window throws headless in the original
	rawset(J, "WndUpgrade", throwing("WndUpgrade"))
	local got = {}
	local ok, err = pcall(function()
		for k = 0, 4 do
			for seed = 1, 3 do
				heroOnLevel()
				local sp =
					Class.make(if k == 0 then J.Recycle elseif k == 2 then J.MagicalInfusion else J.CurseInfusion)
				if k ~= 2 then
					sp:quantity(3)
				end
				hold(sp)
				local target = Class.make(if k == 0 then J.PotionOfHealing else J.WornShortsword)
				hold(target)
				J.Item.curItem = if k == 3 then target else sp
				J.Item.curUser = hero
				local uses = J.Catalog.useCount(Class.of(sp))
				Random.pushGenerator(seed)
				local wnd = "-"
				local rok, rerr = pcall(function()
					sp.itemSelector:onSelect(if k == 4 then nil else target)
				end)
				if not rok then
					check(thrownIn(rerr, "WndUpgrade"), tostring(rerr))
					wnd = "wnd"
				end
				table.insert(
					got,
					line(
						"V",
						k,
						seed,
						wnd,
						chars({}),
						hero._ready,
						pack(),
						itemState(target),
						J.Catalog.useCount(Class.of(sp)) - uses,
						simple(J.Item.curItem),
						Random.Int(),
						takeLog()
					)
				)
				Random.popGenerator()
			end
		end
	end)
	rawset(J, "WndUpgrade", realUpgrade)
	check(ok, tostring(err))
	expect("V", got)
end

return tests
