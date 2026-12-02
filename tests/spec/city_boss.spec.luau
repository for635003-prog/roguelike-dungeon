-- The Dwarf King fight and the city's last levels (CityBossLevel with its custom tilemaps, DwarfKing
-- with DKGhoul, DKMonk, DKWarlock, DKGolem, Summoning, KingDamager and DKBarrior, AmbitiousImpRoom's
-- tilemaps, LastShopLevel with LineBuilder) against the compiled original:
-- tests/fixtures/city_boss.txt, printed by tools/oracle/CityBossOracle.java
-- (bash tools/oracle/run-city-boss.sh). Most records start from the arena CityBossLevel.build()
-- makes under the record's seed, with the hero (a Warrior of 300 HP and level 30) at the entrance
-- and, where needed, the king, and compare what the case does and where the generator stands after
-- it (a probe Random.Int(1000)):
-- - arena, tiles, cells: the map's hash, transitions, throne, pedestals, doors and shop room; the
--   three custom tilemaps' create(), allowWater, image, name and desc; invalidHeroPos over every
--   cell with the top door locked and open, randomRespawnCell for no one and for a golem;
-- - summonpos, seal, unseal, lvlbundle: getSummoningPos with pedestals taken, occupyCell in and
--   below the bottom door, unseal() with and without the Imp's shop earned, and the level's bundle
--   round trip (which spawns the shop when it is earned);
-- - imptiles: AmbitiousImpRoom's QuestEntrance, WallBanners and EntranceBarrier create() over a hall,
--   bare and with the WALL_DECO the room paints under the banners' second row;
-- - dk, dkmin, dkroll, dksummon: the king's and its minions' constructors, its rolls, and the minion
--   summonSubject picks by summons made, at both boss strengths;
-- - dkact1, dkact2, dkact3: one act() of the king in each phase (summons, life links and teleports,
--   the waves of phase 2, the summons of phase 3);
-- - dkdmg, dkdie: damage in each phase (the phase changes, deferred damage, the locked floor's time,
--   the challenge badge's flag), and the king's death;
-- - summoning, damager, barrior, dkimm, dkghoul, dkwarlock, dkrestore: the Summoning acting until it
--   summons or hurts whoever stands on the pedestal, KingDamager, DKBarrior, isImmune and
--   isInvulnerable, the minions' own overrides, and the king's bundle round trip;
-- - lastshop: LastShopLevel.build() at depth 21 over eight seeds (LineBuilder and CityPainter).
--
-- What a headless oracle cannot reach: seal() itself (GameScene.add gives the king no sprite with no
-- scene, and beckon() calls notice(), which shows an alert on it), so the records that need a sealed
-- arena lock it as seal() leaves it; the king's death while the hero lives (bossSlain shows a banner
-- in a scene); and everything drawn. Sprites are never visible here.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
-- the armor abilities Char, Mob and Hero reach through J.opt, loaded before any fake below goes in
for _, n in { "PowerOfMany", "Challenge", "Feint", "ElementalStrike", "AscendedForm", "NaturesPower", "SpiritHawk" } do
	local _ = J[n]
end
local noScene = require("../lib/no_scene")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32
local Json = J.Json
local JArray = J.JArray

local Random = J.Random
local Dungeon = J.Dungeon
local Terrain = J.Terrain
local Actor = J.Actor

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local records: { [string]: { { string } } } = {}
local lines: { [string]: { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/city_boss.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	records[w[1]] = records[w[1]] or {}
	table.insert(records[w[1]], w)
	lines[w[1]] = lines[w[1]] or {}
	table.insert(lines[w[1]], line)
end

local function kv(w: { string }, from: number): { [string]: string }
	local out = {}
	for i = from, #w do
		local k, v = string.match(w[i], "^([^=]+)=(.*)$")
		-- the first of a key a record prints twice: what the case was given, then what it left
		if k and out[k] == nil then
			out[k] = v
		end
	end
	return out
end

local function simple(c: any): string
	local n = Class.name(c)
	return string.match(n, "([^%.%$]+)$") or n
end

local function plain(v: any): any
	if type(v) == "table" and Class.isA(v, Json.Object) then
		local out = {}
		for _, k in v:keys() do
			out[k] = plain(v:opt(k))
		end
		return out
	elseif type(v) == "table" and Class.isA(v, Json.Array) then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = plain(v:opt(i))
		end
		return out
	elseif v == Json.NULL then
		return nil
	end
	return v
end

local function same(a: any, b: any, path: string): string?
	if type(a) == "number" and type(b) == "number" then
		return if a == b or f32(a) == f32(b) then nil else `{path}: {a} ~= {b}`
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return if a == b then nil else `{path}: {tostring(a)} ~= {tostring(b)}`
	end
	for k, v in a do
		-- a MissileWeapon's set_id (the shop's darts) comes from a SecureRandom in the original
		if k == "set_id" then
			continue
		end
		local d = same(v, b[k], `{path}.{k}`)
		if d then
			return d
		end
	end
	for k in b do
		if a[k] == nil then
			return `{path}.{k}: missing`
		end
	end
	return nil
end

local function sameBundle(got: string, want: string, where: string)
	local d = same(plain(Json.decode(want)), plain(Json.decode(got)), "bundle")
	check(d == nil, `{where}: {d}`)
end

local function same_(got: string, want: string)
	check(got == want, string.format("\n got  %s\n want %s", got, want))
end

local function bundleText(m: any): string
	local b = Class.make(J.Bundle)
	m:storeInBundle(b)
	return b:toString()
end

-- the text after "bundle=" on a record line
local function bundleOf(line: string): string
	return (string.match(line, " bundle=(.*)$")) :: string
end

local function probe(): number
	local next = Random.Int(1000)
	Random.popGenerator()
	return next
end

local function cd100(a: any): number
	return Jm.round(f32(f32(a:cooldown()) * 100))
end

local function buffsOf(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, simple(Class.of(b)) .. ":" .. cd100(b))
	end
	table.sort(out)
	return table.concat(out, ",")
end

local LOG: { string } = {}
local function log(s: string)
	table.insert(LOG, s)
end
local function logText(): string
	return table.concat(LOG, ";")
end

local function noop() end

local function fstr(x: number): string
	return Jm.dstr(f32(x))
end

-- the oracle's RecSprite (a MobSprite with a Group for a parent, never visible, logging some calls);
-- a ghoul's also logs idle() and crumple(), a golem's teleParticles()
local function fakeSprite(kind: string?): any
	local s: any = { visible = false, alive = true, exists = true }
	s.parent = {
		add = noop,
		addToFront = noop,
		bringToFront = noop,
		recycle = function(_self: any, c: any): any
			return Class.make(c)
		end,
	}
	for _, m in
		{
			"showAlert",
			"hideAlert",
			"showLost",
			"hideLost",
			"turnTo",
			"idle",
			"add",
			"remove",
			"flash",
			"bloodBurstA",
			"interruptMotion",
			"showSleep",
			"hideSleep",
			"operate",
			"jump",
			"kill",
			"link",
			"resetColor",
			"processStateRemoval",
			"fall",
			"showInvestigate",
			"hideInvestigate",
		}
	do
		s[m] = noop
	end
	function s:showStatusWithIcon(_color: number, text: string)
		log("status " .. text)
	end
	function s:showStatus(_color: number, text: string)
		log("status " .. text)
	end
	function s:place(c: number)
		log("place " .. c)
	end
	function s:move(from: number, to: number)
		log("move " .. from .. " " .. to)
	end
	function s:zap(c: number)
		log("zap " .. c)
	end
	function s:attack(c: number)
		log("attack " .. c)
	end
	function s:die()
		log("die")
	end
	if kind == "ghoul" then
		function s:idle()
			log("idle")
		end
		function s:crumple()
			log("crumple")
		end
	elseif kind == "golem" then
		function s:teleParticles(value: boolean)
			log("teleParticles " .. tostring(value))
		end
	end
	s.emitter = function()
		return Class.make(J.Emitter)
	end
	s.centerEmitter = s.emitter
	s.bottomEmitter = s.emitter
	s.center = function()
		return Class.make(J.PointF)
	end
	s.destinationCenter = s.center
	function s:alpha(a: number?): number?
		if a == nil then
			return self._alpha or 1
		end
		self._alpha = a
		return nil
	end
	s.isVisible = function(self: any): boolean
		return self.visible
	end
	return s
end

local function spriteFor(m: any): any
	return fakeSprite(if Class.isA(m, J.Ghoul) then "ghoul" elseif Class.isA(m, J.Golem) then "golem" else nil)
end

local heapSprite: any = {}
function heapSprite:drop(from: number?)
	log(if from == nil then "sprite drop" else "sprite drop " .. from)
end

-- ---------------- the arena ----------------

local CityBossLevel = J.CityBossLevel
local DwarfKing = J.DwarfKing

local arena: any
local hero: any
local W = 15

local function cell(x: number, y: number): number
	return x + y * W
end

local function newLevel(cls: any): any
	local l = Class.make(cls)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.transitions = Class.make(J.ArrayList)
	l.customTiles = Class.make(J.ArrayList)
	l.customTerrain = Class.make(J.ArrayList)
	l.customWalls = Class.make(J.ArrayList)
	return l
end

local function arenaLevel(): any
	local l = newLevel(CityBossLevel)
	l.drop = function(_self: any, item: any, c: number): any
		log(string.format("drop %sx%d %d", simple(Class.of(item)), item:quantity(), c))
		return { sprite = heapSprite }
	end
	return l
end

-- the arena under the seed: build(), flag maps, the hero at the entrance; no enemies slain (no
-- badge) and no boss shown from an earlier record
local function build(seed: number): any
	Actor.clear()
	J.Statistics.enemiesSlain = 0
	J.BossHealthBar.boss = nil
	J.BossHealthBar.bleed(false)
	local l = arenaLevel()
	Dungeon.level = l
	-- the shop's items (ImpShopRoom.paint) look at the hero
	hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.lvl = 30
	hero.HT = 300
	hero.HP = 300
	Dungeon.hero = hero
	Random.pushGenerator(seed)
	-- the shop's items come from the Generator, whose decks earlier records have drawn from
	J.Generator.fullReset()
	l:build()
	l:buildFlagMaps()
	l:cleanWalls()
	Random.popGenerator()
	W = l:width()
	hero.pos = l:entrance()
	hero.sprite = fakeSprite()
	hero.fieldOfView = JArray.new(l:length(), false)
	Actor.add(hero)
	arena = l
	table.clear(LOG)
	return l
end

local function place(m: any, pos: number): any
	m.pos = pos
	if m.sprite == nil then
		m.sprite = spriteFor(m)
	end
	m.fieldOfView = JArray.new(arena:length(), false)
	arena.mobs:add(m)
	Actor.add(m)
	return m
end

local function king(pos: number): any
	return place(Class.make(DwarfKing), pos)
end

local function rat(pos: number): any
	local r = place(Class.make(J.Rat), pos)
	r.HT = 500
	r.HP = 500
	return r
end

local function mobsOf(): string
	local out = {}
	for _, m in arena.mobs do
		table.insert(out, `{m.pos}:{simple(Class.of(m))}:{m.HP}`)
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function hash(map: any, n: number): number
	local h = 0
	for i = 0, n - 1 do
		h = (h * 31 + map[i]) % 4294967296
	end
	return h
end

local function stateTag(m: any): string
	if m.state == m.SLEEPING then
		return "SLEEPING"
	elseif m.state == m.HUNTING then
		return "HUNTING"
	elseif m.state == m.WANDERING then
		return "WANDERING"
	elseif m.state == m.FLEEING then
		return "FLEEING"
	elseif m.state == m.PASSIVE then
		return "PASSIVE"
	end
	return "?"
end

local function challenge(on: boolean)
	Dungeon.challenges = if on then J.Challenges.STRONGER_BOSSES else 0
end

local function setImp(completed: boolean, score: number)
	-- the oracle sets the quest's private completed and score; complete() sets the same two (and
	-- takes the Imp's landmark off the notes, and adds to the quest scores, which no record reads)
	local Quest = J.Imp.Quest
	Quest.reset()
	if completed then
		J.Notes.reset()
		J.Statistics.questScores = JArray.new(5, 0)
		Quest.complete(score)
	end
end

-- the pedestals and doors as the arena records print them (the class keeps them private)
local PEDESTALS: { number } = {}
local BOTTOM, TOP = 0, 0
do
	local want = kv(records.arena[1], 3)
	for p in string.gmatch(want.pedestals, "%d+") do
		table.insert(PEDESTALS, tonumber(p) :: number)
	end
	local b, t = string.match(want.doors, "^(%d+),(%d+)$")
	BOTTOM, TOP = tonumber(b) :: number, tonumber(t) :: number
end

local function summoning(k: any, pos: number, type_: any, delay: number): any
	local s = Class.make(DwarfKing.Summoning)
	s.pos = pos
	s.summon = type_
	s.delay = delay
	s:attachTo(k)
	return s
end

-- ---------------- the environment of a case ----------------

local function trim(s: string): string
	return (string.gsub(s, "^%s+", ""):gsub("%s+$", ""))
end

local listener = function(text: string): boolean
	log("glog " .. trim(text))
	return false
end

-- the oracle's game: no scene up, a bare cell selector, a camera, the stub CellEmitter, badges
-- loaded, the GLog lines logged, at depth 20
local function env(test: () -> ()): () -> ()
	return function()
		local saved = {
			hero = Dungeon.hero,
			level = Dungeon.level,
			depth = Dungeon.depth,
			challenges = Dungeon.challenges,
		}
		local camera = J.Camera.main
		local game = J.Game.instance
		local version = J.Game.versionCode
		J.Game.instance = {}
		J.Game.versionCode = 932
		local putSelector = noScene.cellSelector(J)
		local putEmitter = noScene.quietCellEmitter(J)
		J.Camera.main = Class.make(J.Camera, 0, 0, 100, 100, 1)
		J.Badges.loadGlobal()
		J.GLog.update:add(listener)
		Dungeon.challenges = 0
		Dungeon.depth = 20
		J.Statistics.bossScores = JArray.new(5, 0)
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		putEmitter()
		putSelector()
		J.Game.instance = game
		J.Game.versionCode = version
		J.Camera.main = camera
		for k, v in saved do
			Dungeon[k] = v
		end
		setImp(false, 0)
		Actor.clear()
		J.Random.resetGenerators()
		if not ok then
			error(err, 0)
		end
	end
end

local tests = {}

local function rle(data: any, n: number): string
	local out = {}
	local i = 0
	while i < n do
		local j = i
		while j < n and data[j] == data[i] do
			j += 1
		end
		table.insert(out, `{data[i]}*{j - i}`)
		i = j
	end
	return table.concat(out, ",")
end

local function text(s: string?): string
	if s == nil then
		return "<null>"
	end
	return (string.gsub(string.gsub(s, " ", "_"), "\n", "\\n"))
end

local function ranges(): string
	local out = {}
	local c = 0
	local n = arena:length()
	while c < n do
		if arena:invalidHeroPos(c) then
			local d = c
			while d + 1 < n and arena:invalidHeroPos(d + 1) do
				d += 1
			end
			table.insert(out, `{c}-{d}`)
			c = d + 1
		else
			c += 1
		end
	end
	return table.concat(out, ",")
end

tests["the arena, its tilemaps and its cells are the original's"] = env(function()
	local LevelTransition = J.LevelTransition
	check(#records.arena == 4, "arena records")
	for i, w in records.arena do
		local seed = tonumber(w[2]) :: number
		build(seed)
		local shop = arena.impShop
		local exit = arena:getTransition(LevelTransition.Type.REGULAR_EXIT)
		Random.pushGenerator(seed)
		local next = probe()
		same_(
			`arena {seed} map={hash(arena.map, arena:length())} w={arena:width()} h={arena:height()} entrance={arena:entrance()} exit={exit:cell()}/{exit.left},{exit.top},{exit.right},{exit.bottom} throne={CityBossLevel.throne} pedestals={table.concat(
				PEDESTALS,
				","
			)} doors={BOTTOM},{TOP} shop={shop.left},{shop.top},{shop.right},{shop.bottom} custom={arena.customTiles:size()},{arena.customTerrain:size()},{arena.customWalls:size()} next={next}`,
			lines.arena[i]
		)
	end
	check(#records.tiles == 12, "tiles records")
	local n = 0
	for _, seed in { 1, 2, 3, 4 } do
		build(seed)
		local all = {}
		for _, list in { arena.customTiles, arena.customTerrain, arena.customWalls } do
			for _, t in list do
				table.insert(all, t)
			end
		end
		for _, t in all do
			n += 1
			local v = t:create()
			local water, names = {}, {}
			for y = 0, t.tileH - 1 do
				for x = 0, t.tileW - 1 do
					if t:allowWater(x, y) then
						table.insert(water, tostring(x + y * t.tileW))
					end
					local nm, d = t:name(x, y), t:desc(x, y)
					if nm ~= nil or d ~= nil then
						table.insert(names, `{x}:{y}:{text(nm)}|{text(d)}`)
					end
					if t:image(x, y) == nil then
						table.insert(names, `{x}:{y}:noimage`)
					end
				end
			end
			same_(
				`tiles {seed} {simple(Class.of(t))} data={rle(v.data, v.data.length)} water={if #water == 0
					then "-"
					else table.concat(water, ",")} names={if #names == 0 then "-" else table.concat(names, ";")}`,
				lines.tiles[n]
			)
		end
	end
	check(#records.cells == 4, "cells records")
	for i, w in records.cells do
		local seed = tonumber(w[2]) :: number
		build(seed)
		local locked = ranges()
		arena.map[TOP] = Terrain.DOOR
		local open = ranges()
		arena.map[TOP] = Terrain.LOCKED_DOOR
		Random.pushGenerator(seed)
		local r1 = arena:randomRespawnCell(nil)
		local r2 = arena:randomRespawnCell(nil)
		local g = Class.make(J.Golem)
		local l1 = arena:randomRespawnCell(g)
		local l2 = arena:randomRespawnCell(g)
		local next = probe()
		same_(`cells {seed} invalid={locked} open={open} respawn={r1},{r2} large={l1},{l2} next={next}`, lines.cells[i])
	end
end)

tests["summoning cells, the bottom door, unsealing and the level's bundle are the original's"] = env(function()
	check(#records.summonpos == 20, "summonpos records")
	for i, w in records.summonpos do
		local seed, taken = tonumber(w[2]) :: number, tonumber(kv(w, 3).taken) :: number
		build(seed)
		local k = king(CityBossLevel.throne)
		for p = 1, taken do
			summoning(k, PEDESTALS[p], DwarfKing.DKGhoul, 3)
		end
		Random.pushGenerator(seed * 10 + taken)
		local pos = arena:getSummoningPos()
		local next = probe()
		same_(`summonpos {seed} taken={taken} pos={pos} next={next}`, lines.summonpos[i])
	end
	check(#records.seal == 16, "seal records")
	for i, w in records.seal do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local heap = tonumber(want.heap) :: number
		build(seed)
		if heap == 1 then
			local h = Class.make(J.Heap)
			h.pos = BOTTOM
			h:drop(Class.make(J.Gold, 15))
			arena.heaps:put(BOTTOM, h)
		end
		hero.pos = if want.at == "door" then BOTTOM else BOTTOM + W
		J.Statistics.qualifiedForBossChallengeBadge = false
		table.clear(LOG)
		Random.pushGenerator(seed * 10 + heap)
		arena:occupyCell(hero)
		local next = probe()
		local boss = nil
		for _, m in arena.mobs do
			if Class.isA(m, DwarfKing) then
				boss = m
			end
		end
		same_(
			`seal {seed} at={want.at} heap={heap} locked={arena.locked} boss={if boss == nil
				then "-"
				else `{boss.pos}:{stateTag(boss)}:{boss.HP}`} bottom={arena.map[BOTTOM]} heaps={arena.heaps.size} qualified={J.Statistics.qualifiedForBossChallengeBadge} buffs={buffsOf(
				hero
			)} [{logText()}] next={next}`,
			lines.seal[i]
		)
	end
	check(#records.unseal == 12, "unseal records")
	for i, w in records.unseal do
		local seed, imp = tonumber(w[2]) :: number, kv(w, 3).imp
		build(seed)
		arena.locked = true
		arena.map[BOTTOM] = Terrain.LOCKED_DOOR
		hero.pos = BOTTOM - W
		setImp(imp ~= "none", if imp == "done" then 1200 else 300)
		table.clear(LOG)
		Random.pushGenerator(seed * 10 + 7)
		arena:unseal()
		local next = probe()
		local shop = arena.impShop
		same_(
			`unseal {seed} imp={imp} locked={arena.locked} bottom={arena.map[BOTTOM]} top={arena.map[TOP]} mobs={mobsOf()} shop={shop:shopSpawned()}/{shop.bottom} heaps={arena.heaps.size} [{logText()}] next={next}`,
			lines.unseal[i]
		)
		setImp(false, 0)
	end
	check(#records.lvlbundle == 4, "lvlbundle records")
	for i, w in records.lvlbundle do
		local seed, imp = tonumber(w[2]) :: number, kv(w, 3).imp
		build(seed)
		if imp == "done" then
			arena.map[TOP] = Terrain.DOOR
		end
		setImp(imp == "done", 1200)
		local b = Class.make(J.Bundle)
		arena:storeInBundle(b)
		local back = arenaLevel()
		Dungeon.level = back
		Random.pushGenerator(seed + 50)
		back:restoreFromBundle(b)
		Random.popGenerator()
		local again = Class.make(J.Bundle)
		back:storeInBundle(again)
		sameBundle(again:toString(), bundleOf(lines.lvlbundle[i]), `lvlbundle {seed} {imp}`)
		setImp(false, 0)
		Dungeon.level = arena
	end
end)

tests["the Imp's vault tilemaps are the original's"] = env(function()
	local AmbitiousImpRoom = J.AmbitiousImpRoom
	check(#records.imptiles == 36, "imptiles records")
	local n = 0
	for _, seed in { 1, 2, 3 } do
		for _, walls in { "closed", "doors", "room", "roomdoors" } do
			local l = newLevel(J.CityLevel)
			l:setSize(20, 20)
			for c = 0, l:length() - 1 do
				local x, y = c % 20, c // 20
				l.map[c] = if x >= 4 and x <= 12 and y >= 4 and y <= 12 then Terrain.EMPTY else Terrain.WALL
			end
			-- the WALL_DECO the room's paint() puts under the banners' second row
			if walls == "room" or walls == "roomdoors" then
				l.map[4 + 4 * 20] = Terrain.WALL_DECO
				l.map[10 + 4 * 20] = Terrain.WALL_DECO
			end
			if walls == "doors" or walls == "roomdoors" then
				l.map[5 + 3 * 20] = Terrain.DOOR
				l.map[9 + 3 * 20] = Terrain.DOOR
				l.map[3 + 4 * 20] = Terrain.DOOR
				l.map[8 + 4 * 20] = Terrain.PEDESTAL
			end
			l:buildFlagMaps()
			Dungeon.level = l
			local ts = {
				Class.make(AmbitiousImpRoom.QuestEntrance),
				Class.make(AmbitiousImpRoom.WallBanners),
				Class.make(AmbitiousImpRoom.EntranceBarrier),
			}
			ts[1]:pos(6, 6)
			ts[2]:pos(4, 3)
			ts[3]:pos(7, 7)
			for _, t in ts do
				n += 1
				Random.pushGenerator(seed)
				local v = t:create()
				local next = probe()
				local noimg, names = {}, {}
				for y = 0, t.tileH - 1 do
					for x = 0, t.tileW - 1 do
						if t:image(x, y) == nil then
							table.insert(noimg, tostring(x + y * t.tileW))
						end
						if t:name(x, y) ~= nil then
							table.insert(names, `{x + y * t.tileW}:{text(t:name(x, y))}|{text(t:desc(x, y))}`)
						end
					end
				end
				same_(
					`imptiles {seed} {simple(Class.of(t))} walls={walls} data={rle(v.data, v.data.length)} xy={fstr(v.x)},{fstr(
						v.y
					)} noimage={table.concat(noimg, ",")} names={if #names == 0
						then "-"
						else table.concat(names, ";")} next={next}`,
					lines.imptiles[n]
				)
			end
		end
	end
end)

-- ---------------- the Dwarf King ----------------

local function kingState(k: any): string
	return `phase={k.phase} made={k.summonsMade} scd={fstr(k.summonCooldown)} acd={fstr(k.abilityCooldown)} last={k.lastAbility} HP={k.HP} shield={k:shielding()} pos={k.pos}`
end

local function summonsOf(k: any): string
	local out = {}
	for _, s in k:buffs(DwarfKing.Summoning) do
		table.insert(out, `{s:getPos()}:{simple(s.summon)}:{s.delay}`)
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function props(m: any): string
	local out = {}
	for _, p in m._properties do
		table.insert(out, p:name())
	end
	table.sort(out)
	return table.concat(out, ",")
end

-- each at its own distance from the king's 7,33: the king picks the furthest, and among equals the
-- original's HashSet of mobs follows identity hashes
local function subjects()
	place(Class.make(J.Ghoul), cell(4, 28))
	place(Class.make(J.Monk), cell(10, 30))
	place(Class.make(J.Warlock), cell(5, 35))
	place(Class.make(J.Golem), cell(11, 32))
end

local function links(): string
	local out = {}
	for _, m in arena.mobs do
		for _, l in m:buffs(J.LifeLink) do
			local o = Actor.findById(l.object)
			table.insert(out, `{m.pos}>{if Class.isA(o, J.Char) then o.pos else -1}`)
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

tests["the king and its minions are made, roll and summon as the original's"] = env(function()
	check(#records.dk == 4, "dk records")
	for i, w in records.dk do
		local seed, chal = tonumber(w[2]) :: number, kv(w, 3).chal
		challenge(chal == "1")
		Random.pushGenerator(seed)
		local k = Class.make(DwarfKing)
		local next = probe()
		local line = lines.dk[i]
		same_(
			`dk {seed} chal={chal} HP={k.HP} HT={k.HT} def={k._defenseSkill} EXP={k.EXP} props={props(k)} min={k.MIN_COOLDOWN} max={k.MAX_COOLDOWN} next={next}`,
			(string.match(line, "^(.-) bundle=")) :: string
		)
		sameBundle(bundleText(k), bundleOf(line), `dk {seed} {chal}`)
	end
	challenge(false)
	check(#records.dkmin == 4, "dkmin records")
	for i, name in { "DKGhoul", "DKMonk", "DKWarlock", "DKGolem" } do
		local m = Class.make(DwarfKing[name])
		same_(`dkmin {name} HP={m.HP} props={props(m)} state={stateTag(m)} maxLvl={m.maxLvl}`, lines.dkmin[i])
	end
	check(#records.dkroll == 3, "dkroll records")
	for i, w in records.dkroll do
		local seed = tonumber(w[2]) :: number
		local k = Class.make(DwarfKing)
		Random.pushGenerator(seed)
		local dmg, dr = {}, {}
		for j = 1, 5 do
			dmg[j] = k:damageRoll()
		end
		local acc = k:attackSkill(nil)
		for j = 1, 5 do
			dr[j] = k:drRoll()
		end
		local next = probe()
		same_(
			`dkroll {seed} dmg={table.concat(dmg, ",")} acc={acc} dr={table.concat(dr, ",")} next={next}`,
			lines.dkroll[i]
		)
	end
	check(#records.dksummon == 40, "dksummon records")
	for i, w in records.dksummon do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local made = tonumber(want.made) :: number
		challenge(want.chal == "1")
		build(seed)
		local k = king(CityBossLevel.throne)
		k.summonsMade = made
		Random.pushGenerator(seed * 100 + made)
		local ret = k:summonSubject(3)
		local next = probe()
		same_(
			`dksummon {seed} chal={want.chal} made={made} ret={ret} summons={summonsOf(k)} next={next}`,
			lines.dksummon[i]
		)
	end
end)

tests["the king acts in each phase as the original's"] = env(function()
	check(#records.dkact1 == 144, "dkact1 records")
	for i, w in records.dkact1 do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local scd, acd = tonumber(want.scd) :: number, tonumber(want.acd) :: number
		local last, subj = tonumber(want.last) :: number, tonumber(want.subj) :: number
		challenge(want.chal == "1")
		build(seed)
		local k = king(cell(7, 33))
		hero.pos = cell(7, 35)
		k.state = k.HUNTING
		k.enemy = hero
		k.summonCooldown = f32(scd)
		k.abilityCooldown = f32(acd)
		k.lastAbility = last
		if subj == 1 then
			subjects()
		end
		table.clear(LOG)
		Random.pushGenerator(seed * 1000 + (scd * 10 + acd) + last * 7 + subj)
		local ret = k:act()
		local next = probe()
		same_(
			`dkact1 {seed} chal={want.chal} scd={want.scd} acd={want.acd} last={last} subj={subj} ret={ret} {kingState(
				k
			)} summons={summonsOf(k)} links={links()} mobs={mobsOf()} hero={hero.pos} [{logText()}] next={next}`,
			lines.dkact1[i]
		)
	end
	check(#records.dkact2 == 120, "dkact2 records")
	for i, w in records.dkact2 do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local made, shield = tonumber(want.made) :: number, tonumber(want.shield) :: number
		challenge(want.chal == "1")
		build(seed)
		local k = king(CityBossLevel.throne)
		k.phase = 2
		k.summonsMade = made
		J.Buff.affect(k, DwarfKing.DKBarrior):setShield(shield)
		table.clear(LOG)
		Random.pushGenerator(seed * 1000 + made * 10 + shield // 30)
		local ret = k:act()
		local next = probe()
		same_(
			`dkact2 {seed} chal={want.chal} made={made} shield={shield} ret={ret} {kingState(k)} summons={summonsOf(k)} time={cd100(
				k
			)} [{logText()}] next={next}`,
			lines.dkact2[i]
		)
	end
	challenge(false)
	check(#records.dkact3 == 15, "dkact3 records")
	for i, w in records.dkact3 do
		local seed, have = tonumber(w[2]) :: number, tonumber(kv(w, 3).have) :: number
		build(seed)
		local k = king(cell(7, 29))
		k.phase = 3
		k.summonsMade = 1
		for p = 1, have do
			summoning(k, PEDESTALS[p], DwarfKing.DKGhoul, 2)
		end
		table.clear(LOG)
		Random.pushGenerator(seed * 10 + have)
		local ret = k:act()
		local next = probe()
		same_(
			`dkact3 {seed} have={have} ret={ret} {kingState(k)} summons={summonsOf(k)} [{logText()}] next={next}`,
			lines.dkact3[i]
		)
	end
end)

tests["the king takes damage and dies as the original's"] = env(function()
	check(#records.dkdmg == 192, "dkdmg records")
	for i, w in records.dkdmg do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local phase, hp, dmg = tonumber(want.phase) :: number, tonumber(want.HP) :: number, tonumber(want.dmg) :: number
		challenge(want.chal == "1")
		build(seed)
		local k = king(cell(7, 33))
		k.phase = phase
		k.HP = hp
		if phase == 2 then
			J.Buff.affect(k, DwarfKing.DKBarrior):setShield(40)
		end
		subjects()
		local r = rat(cell(2, 30))
		J.Buff.affect(hero, J.LockedFloor)
		local src = if want.src == "hero"
			then hero
			elseif want.src == "rat" then r
			elseif want.src == "damager" then Class.make(DwarfKing.KingDamager)
			else Class.make(J.Viscosity.DeferedDamage)
		J.Statistics.qualifiedForBossChallengeBadge = true
		table.clear(LOG)
		Random.pushGenerator(seed * 1000 + phase * 100 + hp + dmg)
		k:damage(dmg, src)
		local next = probe()
		local lock = hero:buff(J.LockedFloor)
		same_(
			`dkdmg {seed} chal={want.chal} phase={phase} HP={hp} dmg={dmg} src={want.src} {kingState(k)} props={props(k)} buffs={buffsOf(
				k
			)} mobs={mobsOf()} lock={fstr(lock.left)} qualified={J.Statistics.qualifiedForBossChallengeBadge} alive={k:isAlive()} [{logText()}] next={next}`,
			lines.dkdmg[i]
		)
	end
	challenge(false)
	check(#records.dkdie == 8, "dkdie records")
	for i, w in records.dkdie do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local onThrone, heap = tonumber(want.onThrone) :: number, tonumber(want.heap) :: number
		build(seed)
		arena.locked = true
		arena.map[BOTTOM] = Terrain.LOCKED_DOOR
		hero.pos = BOTTOM - W
		local k = king(if onThrone == 1 then CityBossLevel.throne else cell(9, 33))
		k.phase = 3
		k.HP = 0
		subjects()
		if heap == 1 then
			local h = Class.make(J.Heap)
			h.pos = CityBossLevel.throne
			h:drop(Class.make(J.Gold, 20))
			arena.heaps:put(CityBossLevel.throne, h)
		end
		J.Buff.affect(hero, J.Degrade, 5)
		hero.HP = 0
		J.Statistics.bossScores[3] = 0
		table.clear(LOG)
		Random.pushGenerator(seed * 10 + onThrone * 2 + heap)
		k:die(nil)
		local next = probe()
		same_(
			`dkdie {seed} onThrone={onThrone} heap={heap} mobs={mobsOf()} heaps={arena.heaps.size} locked={arena.locked} score={J.Statistics.bossScores[3]} bottom={arena.map[BOTTOM]} top={arena.map[TOP]} hero={buffsOf(
				hero
			)} [{logText()}] next={next}`,
			lines.dkdie[i]
		)
	end
end)

tests["the summoning, the king's damager and barrier are the original's"] = env(function()
	check(#records.summoning == 96, "summoning records")
	for i, w in records.summoning do
		local seed, want = tonumber(w[2]) :: number, kv(w, 3)
		local phase = tonumber(want.phase) :: number
		challenge(want.chal == "1")
		build(seed)
		local k = king(CityBossLevel.throne)
		k.phase = phase
		local p = PEDESTALS[1]
		if want.on == "hero" then
			hero.pos = p
		elseif want.on == "sheep" then
			place(Class.make(J.Sheep), p)
		elseif want.on == "boxed" then
			rat(p)
			for _, d in J.PathFinder.NEIGHBOURS8 do
				if arena.passable[p + d] and Actor.findChar(p + d) == nil then
					rat(p + d)
				end
			end
		end
		local s = summoning(k, p, DwarfKing[want.type], 2)
		table.clear(LOG)
		Random.pushGenerator(seed * 100 + phase * 10 + tonumber(want.chal) :: number)
		local steps = {}
		local n = 0
		while n < 3 and s.target ~= nil and k:buff(DwarfKing.Summoning) == s do
			s:act()
			table.insert(steps, `{s.delay}:{s:getPos()}`)
			n += 1
		end
		local next = probe()
		local spawned = {}
		for _, m in arena.mobs do
			if not (Class.isA(m, DwarfKing) or Class.isA(m, J.Rat) or Class.isA(m, J.Sheep)) then
				table.insert(spawned, `{m.pos}:{simple(Class.of(m))}:{stateTag(m)}:{m.maxLvl}:{buffsOf(m)}`)
			end
		end
		same_(
			`summoning {seed} type={want.type} on={want.on} phase={phase} chal={want.chal} steps={table.concat(
				steps,
				","
			)} spawned={table.concat(spawned)} mobs={mobsOf()} king={k.HP} hero={hero.HP} [{logText()}] next={next}`,
			lines.summoning[i]
		)
	end
	challenge(false)
	check(#records.damager == 4, "damager records")
	for i, w in records.damager do
		local want = kv(w, 2)
		challenge(want.chal == "1")
		build(1)
		local k = king(CityBossLevel.throne)
		k.phase = 2
		local g = place(Class.make(J.Ghoul), cell(4, 28))
		g.alignment = J.Char.Alignment.valueOf(want.align)
		local d = J.Buff.affect(g, DwarfKing.KingDamager)
		table.clear(LOG)
		d:act()
		local after = buffsOf(g)
		local kingAfterAct = k.HP
		d:detach()
		same_(
			`damager align={want.align} chal={want.chal} afterAct={after}:{kingAfterAct} king={k.HP} mobs={mobsOf()} [{logText()}]`,
			lines.damager[i]
		)
	end
	challenge(false)
	build(1)
	local k = king(CityBossLevel.throne)
	local b = J.Buff.affect(k, DwarfKing.DKBarrior)
	b:setShield(100)
	local sh = {}
	for j = 1, 3 do
		b:act()
		sh[j] = b:shielding()
	end
	same_(`barrior shields={table.concat(sh, ",")} icon={b:icon()}`, lines.barrior[1])
	check(#records.dkimm == 6, "dkimm records")
	local n = 0
	for phase = 1, 3 do
		for doom = 0, 1 do
			n += 1
			build(1)
			k = king(CityBossLevel.throne)
			k.phase = phase
			if doom == 1 then
				J.Buff.affect(k, J.Doom)
			end
			same_(
				`dkimm phase={phase} doom={doom} immune={k:isImmune(J.Doom)} invuln={k:isInvulnerable(
					DwarfKing.KingDamager
				)},{k:isInvulnerable(J.Rat)} alive={k:isAlive()}`,
				lines.dkimm[n]
			)
		end
	end
end)

tests["the minions' overrides and the king's bundle are the original's"] = env(function()
	check(#records.dkghoul == 2, "dkghoul records")
	for i, seed in { 81, 82 } do
		build(seed)
		local g = place(Class.make(DwarfKing.DKGhoul), cell(4, 28))
		table.clear(LOG)
		Random.pushGenerator(seed)
		g:act()
		local next = probe()
		same_(`dkghoul {seed} partner={g.partnerID} mobs={mobsOf()} [{logText()}] next={next}`, lines.dkghoul[i])
	end
	check(#records.dkwarlock == 2, "dkwarlock records")
	for i, e in { "hero", "rat" } do
		build(91)
		local w = place(Class.make(DwarfKing.DKWarlock), cell(7, 30))
		local t = if e == "hero" then hero else rat(cell(7, 33))
		if e == "hero" then
			hero.pos = cell(7, 33)
		end
		w.enemy = t
		J.Statistics.bossScores[3] = 1000
		Random.pushGenerator(91)
		w:zap()
		local next = probe()
		same_(`dkwarlock enemy={e} score={J.Statistics.bossScores[3]} next={next}`, lines.dkwarlock[i])
	end
	check(#records.dkrestore == 3, "dkrestore records")
	for phase = 1, 3 do
		build(1)
		local k = Class.make(DwarfKing)
		k.pos = CityBossLevel.throne
		k.phase = phase
		k.summonsMade = 5
		k.summonCooldown = f32(2.5)
		k.abilityCooldown = f32(7.25)
		k.lastAbility = 2
		local b = Class.make(J.Bundle)
		k:storeInBundle(b)
		local back = Class.make(DwarfKing)
		back:restoreFromBundle(b)
		local line = lines.dkrestore[phase]
		same_(
			`dkrestore phase={phase} props={props(back)} bleeding={J.BossHealthBar.isBleeding()}`,
			(string.match(line, "^(.-) bundle=")) :: string
		)
		sameBundle(bundleText(back), bundleOf(line), `dkrestore {phase}`)
	end
end)

-- ---------------- the last shop ----------------

tests["the last shop level is built as the original's"] = env(function()
	check(#records.lastshop == 8, "lastshop records")
	Dungeon.depth = 21
	for i, w in records.lastshop do
		local seed = tonumber(w[2]) :: number
		Actor.clear()
		local l = Class.make(J.LastShopLevel)
		Dungeon.level = l
		-- a fresh hero, and the Generator's decks fresh for the shop's items
		hero = Class.make(J.Hero)
		hero.heroClass = J.HeroClass.WARRIOR
		hero.lvl = 30
		hero.HT = 300
		hero.HP = 300
		Dungeon.hero = hero
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		repeat
			l.mobs = Class.make(J.HashSet)
			l.heaps = Class.make(J.SparseArray)
			l.blobs = Class.make(J.HashMap)
			l.plants = Class.make(J.SparseArray)
			l.traps = Class.make(J.SparseArray)
			l.transitions = Class.make(J.ArrayList)
			l.customTiles = Class.make(J.ArrayList)
			l.customTerrain = Class.make(J.ArrayList)
			l.customWalls = Class.make(J.ArrayList)
		until l:build()
		local next = probe()
		local rooms = {}
		local doors = 0
		for _, r in l._rooms do
			table.insert(rooms, `{simple(Class.of(r))}:{r.left},{r.top},{r.right},{r.bottom}`)
			doors += r.connected:size()
		end
		same_(
			`lastshop {seed} map={hash(l.map, l:length())} w={l:width()} h={l:height()} feeling={l.feeling:name()} entrance={l:entrance()} exit={l:exit()} rooms={table.concat(
				rooms,
				";"
			)} doors={doors} next={next}`,
			lines.lastshop[i]
		)
	end
end)

return tests
