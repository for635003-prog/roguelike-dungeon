-- The bombs give the original's results: every Y*, X* line of tests/fixtures/rings_food_bombs.txt,
-- printed by tools/oracle/RingsFoodBombsOracle.java from the original compiled headless
-- (bash tools/oracle/run-rings-food-bombs.sh), is rebuilt here from the same calls on the port:
-- every bomb's fields, value, text, save and reach, its description at depth 8 and with no hero;
-- Bomb.random() under 20 seeds; every bomb blowing up in the middle of the level under three
-- seeds at depths 1 and 7 (the chars round it, one undead and one ally, their HP and buffs, the
-- sheep, the terrain it burnt, the heaps it caught, a bomb among them going off too, the blobs and
-- plants it left, the log and the next draw); lit fuses burning down; the noisemaker's alarm,
-- pick-up, freeze, save and the char that sets it off; fuses frozen, snuffed by a pick-up, saved
-- and read back, and lost; the double bomb's pick-up; a heap burning with a regrowth bomb in it.
--
-- The world is tests/lib/rfb_world.luau's. The oracle replaces CellEmitter and Lightning, view
-- classes that need a scene, with headless doubles; the world's CellEmitter does what the
-- oracle's does (a new Emitter, whose start draws from Random). Item.onThrow calls the dropped
-- heap's sprite, which neither side has headless: both throw there (throwEX), after the fuse is lit
-- and the bomb lies on the level. Bomb's lightingFuse is private: the port sets it the way the
-- game does, with execute(hero, LIGHTTHROW), where the oracle sets the field.
local A = require("../lib/rfb_world")
local J, Class = A.J, A.Class
local line, fb, esc, cname, oname = A.line, A.fb, A.esc, A.cname, A.oname
local want, expect, canonLines, world, gems = A.want, A.expect, A.canonLines, A.world, A.gems

local tests = {}

local BOMBS = {
	"Bomb",
	"Bomb$DoubleBomb",
	"Bomb$ConjuredBomb",
	"Firebomb",
	"FrostBomb",
	"spd/items/bombs/SmokeBomb",
	"WoollyBomb",
	"FlashBangBomb",
	"HolyBomb",
	"ShrapnelBomb",
	"RegrowthBomb",
	"ArcaneBomb",
	"Noisemaker",
}

local function bombClass(n: string): any
	if string.find(n, "/", 1, true) then
		return J.get(n)
	end
	local outer, inner = string.match(n, "^([^%$]+)%$?(.*)$")
	local c = J[outer :: string]
	if inner ~= "" then
		c = c[inner]
	end
	return c
end

local W = A.W

tests["every bomb: fields, value, text, save, reach; random()"] = A.env(function()
	local got = {}
	world()
	gems(6)
	local hero = A.hero
	for _, n in BOMBS do
		local cl = bombClass(n)
		local c = cname(cl)
		local b = Class.make(cl)
		b:quantity(2)
		table.insert(
			got,
			line(
				"YS",
				c,
				"q2",
				b:image(),
				b.stackable,
				b.bones,
				b:isUpgradable(),
				b:isIdentified(),
				b:defaultAction(),
				A.joined(b:actions(hero)),
				b:value(),
				b:quantity()
			)
		)
		table.insert(got, line("YN", c, "q2", esc(b:name())))
		table.insert(got, line("YT", c, "q2", esc(b:title())))
		table.insert(got, line("YD", c, "q2", esc(b:desc())))
		table.insert(got, line("YI", c, "q2", esc(b:info())))
		table.insert(got, line("YB", c, "q2", A.bundleOf(b)))
		table.insert(got, line("XR", c, b:explodesDestructively(), b:explosionRange()))
		J.Dungeon.depth = 8
		table.insert(got, line("YX", c, "d8", esc(b:desc())))
		J.Dungeon.hero = nil
		table.insert(got, line("YX", c, "nohero", esc(b:desc())))
		J.Dungeon.hero = hero
		J.Dungeon.depth = 1
	end
	for seed = 0, 19 do
		J.Random.pushGenerator(seed)
		local b = Class.make(J.Bomb)
		table.insert(got, line("XQ", seed, oname(b:random())))
		J.Random.popGenerator()
	end
	expect(canonLines(want({ "YS", "YN", "YT", "YD", "YI", "YB", "XR", "YX", "XQ" })), canonLines(got), "bomb stats")
end)

local initialMap: any = nil

local function bombWorld(depth: number)
	world()
	gems(6)
	J.Dungeon.depth = depth
	J.Random.pushGenerator(77)
	J.Generator.fullReset()
	J.Random.popGenerator()
	local hero = A.hero
	hero.HP, hero.HT = 100, 100
	local Alignment = J.Char.Alignment
	A.tchar(Alignment.ENEMY, A.CHARS[1])
	A.tchar(Alignment.ENEMY, A.CHARS[2]):prop(J.Char.Property.UNDEAD)
	A.tchar(Alignment.ENEMY, A.CHARS[3])
	A.tchar(Alignment.ENEMY, A.CHARS[4])
	A.tchar(Alignment.ALLY, 8 + 9 * W).HP = 20
	local level = A.level
	level:drop(Class.make(J.PotionOfHealing), 6 + 8 * W)
	level:drop(Class.make(J.Bomb), 7 + 5 * W)
	local h = level:drop(Class.make(J.MysteryMeat), 7 + 9 * W)
	h:drop(Class.make(J.Food))
	initialMap = table.clone(level.map)
	table.clear(A.LOG)
end

local function buffs(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		local n = string.match(Class.name(Class.of(b)), "([^%.]+)$")
		table.insert(out, n .. ":" .. A.str(fb(b:cooldown())))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function state(got: { string }, tag: string)
	local level = A.level
	local chars = {}
	for _, ch in J.Actor.chars() do
		table.insert(chars, ch)
	end
	table.sort(chars, function(a: any, b: any): boolean
		return a.pos < b.pos
	end)
	for _, ch in chars do
		table.insert(got, line("XC", tag, ch.pos, ch.HP, ch:isAlive(), buffs(ch)))
	end
	local mobs = {}
	for _, m in level.mobs do
		table.insert(mobs, m.pos)
	end
	table.sort(mobs)
	local ms = {}
	for i, p in mobs do
		ms[i] = A.str(p)
	end
	table.insert(got, line("XM", tag, "[" .. table.concat(ms, ",") .. "]"))
	local map = {}
	for i = 0, level:length() - 1 do
		if level.map[i] ~= initialMap[i] then
			table.insert(map, A.str(i) .. ":" .. A.str(level.map[i]) .. ",")
		end
	end
	table.insert(got, line("XT", tag, if #map == 0 then "-" else table.concat(map)))
	local heaps = {}
	for _, heap in level.heaps:valueList() do
		table.insert(heaps, heap.pos)
	end
	table.sort(heaps)
	for _, pos in heaps do
		local sb = {}
		for _, it in level.heaps:get(pos).items do
			table.insert(sb, oname(it) .. "x" .. A.str(it:quantity()) .. ",")
		end
		table.insert(got, line("XH", tag, pos, table.concat(sb)))
	end
	local blobs = {}
	for _, blob in level.blobs:values() do
		local sb = { oname(blob), " ", A.str(blob.volume), " " }
		for i = 0, blob.cur.length - 1 do
			if blob.cur[i] > 0 then
				table.insert(sb, A.str(i) .. ":" .. A.str(blob.cur[i]) .. ",")
			end
		end
		table.insert(blobs, table.concat(sb))
	end
	table.sort(blobs)
	for _, s in blobs do
		table.insert(got, line("XB", tag, s))
	end
	local plants = {}
	for _, p in level.plants:valueList() do
		table.insert(plants, p.pos)
	end
	table.sort(plants)
	for _, pos in plants do
		table.insert(got, line("XP", tag, pos, oname(level.plants:get(pos))))
	end
	table.insert(got, line("XS", tag, J.Statistics.enemiesSlain, J.Random.Int(1000)))
	A.log(tag, got)
end

local STATE_TAGS = { "XE", "XC", "XM", "XT", "XH", "XB", "XP", "XS", "EL" }
local FUSE_TAGS = { "XE", "XC", "XM", "XT", "XH", "XB", "XP", "XS", "EL", "XF", "XN", "XG" }

-- the blasts' state and log lines (their second word names the bomb class)
local function stateLines(prefixes: { string }): { string }
	local out = {}
	for _, l in A.fixture do
		local tag, second = string.match(l, "^(%S+) (%S+)")
		if tag and table.find(STATE_TAGS, tag) then
			for _, p in prefixes do
				if string.sub(second, 1, #p) == p then
					table.insert(out, l)
					break
				end
			end
		end
	end
	A.check(#out > 0, "no lines for " .. table.concat(prefixes, ","))
	return out
end

-- the fuse cases' lines: the oracle prints them last, from its first XF line on
local function fuseLines(): { string }
	local out = {}
	local on = false
	for _, l in A.fixture do
		local tag = string.match(l, "^(%S+)")
		on = on or tag == "XF"
		if on and table.find(FUSE_TAGS, tag) then
			table.insert(out, l)
		end
	end
	return out
end

tests["every bomb blowing up, under seeds at depths 1 and 7"] = A.env(function()
	local got = {}
	for _, n in BOMBS do
		local cl = bombClass(n)
		for _, depth in { 1, 7 } do
			for seed = 0, 2 do
				bombWorld(depth)
				local b = Class.make(cl)
				local tag = cname(cl) .. "/" .. depth .. "/" .. seed
				J.Random.pushGenerator(seed)
				local ok = pcall(function()
					b:explode(A.BLAST)
				end)
				if not ok then
					table.insert(got, line("XE", tag, "EX"))
				end
				state(got, tag)
				J.Random.popGenerator()
			end
		end
	end
	expect(canonLines(stateLines({ "items.bombs" })), canonLines(got), "blasts")
end)

-- lights the bomb's fuse and throws it at cell: execute(hero, LIGHTTHROW) sets the private
-- lightingFuse, as the game does, and an action that is not LIGHTTHROW clears it after
local function lightAndThrow(got: { string }, b: any, cell: number, tag: string)
	local hero = A.hero
	b:execute(hero, "LIGHTTHROW")
	local ok = pcall(function()
		b:onThrow(cell)
	end)
	if not ok then
		table.insert(got, line("XF", tag, "throwEX"))
	end
	b:execute(hero, "NONE")
	local heap = A.level.heaps:get(cell)
	table.insert(
		got,
		line(
			"XF",
			tag,
			"lit",
			oname(b.fuse),
			if b.fuse == nil then "-" else A.str(fb(b.fuse:cooldown())),
			heap ~= nil and heap.items:contains(b)
		)
	)
end

tests["fuses: burning down, the noisemaker, frozen, picked up, saved, lost"] = A.env(function()
	local Random = J.Random
	local got = {}
	local cell = 10 + 10 * W
	for _, n in { "Bomb", "ArcaneBomb", "Firebomb" } do
		bombWorld(2)
		local cl = J[n]
		local b = Class.make(cl)
		local tag = cname(cl)
		Random.pushGenerator(5)
		lightAndThrow(got, b, cell, tag)
		local f = b.fuse
		table.insert(got, line("XF", tag, "act", f:act(), b.fuse == nil, A.level.heaps:get(cell) == nil))
		state(got, "fuse/" .. tag)
		Random.popGenerator()
	end

	bombWorld(2)
	local hero = A.hero
	local nm = Class.make(J.Noisemaker)
	Random.pushGenerator(6)
	lightAndThrow(got, nm, cell, "noise")
	local nf = nm.fuse
	for k = 0, 8 do
		local r = nf:act()
		table.insert(
			got,
			line("XN", k, r, nf.triggered, nf.left, fb(nf:cooldown()), nm.fuse == nf, A.level.heaps:get(cell) ~= nil)
		)
		if k == 2 then
			table.insert(got, line("XN", "pickup", nm:doPickUp(hero, cell)))
			table.insert(got, line("XN", "freeze", nf:freeze(), nm.fuse == nf))
			local bd = Class.make(J.Bundle)
			bd:put("b", nf)
			local back = A.reread(bd):get("b")
			table.insert(got, line("XN", "read", oname(back), back.triggered, back.left))
		end
	end
	A.log("noise", got)
	A.tchar(J.Char.Alignment.ENEMY, cell)
	table.insert(got, line("XN", "step", nf:act(), nm.fuse == nil))
	state(got, "fuse/noise")
	Random.popGenerator()

	bombWorld(2)
	hero = A.hero
	local b = Class.make(J.Bomb)
	lightAndThrow(got, b, cell, "freeze")
	A.level.heaps:get(cell):freeze()
	table.insert(got, line("XG", "freeze", b.fuse == nil))
	b = Class.make(J.Bomb)
	lightAndThrow(got, b, cell + 1, "pick")
	table.insert(
		got,
		line("XG", "pick", b:doPickUp(hero, cell + 1), b.fuse == nil, hero.belongings.backpack.items:contains(b))
	)
	A.log("pick", got)
	b = Class.make(J.Bomb)
	lightAndThrow(got, b, cell + 2, "save")
	local bd = Class.make(J.Bundle)
	bd:put("item", b)
	table.insert(got, line("XG", "save", string.find(A.bundleOf(b), "fuse", 1, true) ~= nil))
	local back = A.reread(bd):get("item")
	table.insert(
		got,
		line(
			"XG",
			"read",
			oname(back.fuse),
			back.fuse ~= nil and back.fuse.bomb == back,
			back:isSimilar(b),
			Class.make(J.Bomb):isSimilar(Class.make(J.Bomb))
		)
	)
	local lost = b.fuse
	A.level.heaps:get(cell + 2).items:remove(b)
	table.insert(got, line("XG", "lost", lost:act(), b.fuse == nil))
	local stale = Class.make(J.Bomb.Fuse):ignite(Class.make(J.Bomb))
	table.insert(got, line("XG", "stale", stale:act()))

	bombWorld(2)
	hero = A.hero
	local db = Class.make(J.Bomb.DoubleBomb)
	A.level:drop(db, cell)
	local items = hero.belongings.backpack.items
	table.insert(
		got,
		line("XG", "double", db:doPickUp(hero, cell), items:size(), items:get(items:size() - 1):quantity())
	)
	A.log("double", got)

	bombWorld(1)
	local hp = A.level:drop(Class.make(J.RegrowthBomb), cell)
	hp:drop(Class.make(J.MysteryMeat))
	Random.pushGenerator(9)
	local ok = pcall(function()
		hp:burn()
	end)
	if not ok then
		table.insert(got, line("XG", "burnEX"))
	end
	state(got, "burn")
	Random.popGenerator()

	expect(canonLines(fuseLines()), canonLines(got), "fuses")
end)

tests.__cleanup = A.cleanup

return tests
