-- The exotic scrolls and the spells give the original's results: every line of
-- tests/fixtures/scrolls_spells.txt, printed by tools/oracle/ScrollsSpellsOracle.java from the
-- original compiled headless (bash tools/oracle/run-scrolls-spells.sh), is rebuilt here from the
-- same calls on the port: ExoticScroll's two maps in their order; each class's fields, actions,
-- value, energy, glow, text and save (the exotics unknown, known and anonymous); values at every
-- quantity a recipe gives; the states the text, glow and save depend on (a beacon's tracker and a
-- pre-v3.3.0 destination, a reclaimed trap, every imbue of SummonElemental as a save brings it
-- back) and their round trips; which recipes match a set of ingredients, their cost, sample output
-- and what brewing leaves; Recycle under five seeds on a scroll, an exotic scroll, a potion, a seed
-- and a stone; MagicalInfusion.upgradeItem, WildEnergy.affectTarget and BeaconOfReturning.setBeacon.
--
-- What the original cannot run headless the oracle leaves out (see its header): the targeted
-- spells that read a level (PhaseShift, TelekineticGrab, ReclaimTrap), CurseInfusion, whose first
-- line bursts a CellEmitter on the scene, UnstableSpell's cast and the exotic scrolls' doRead,
-- which read scrolls and open windows on the scene. ScrollToStone's brew asks Game for the scene;
-- it is another package's recipe and is only matched here.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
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

local fixture: { string } = {}
for l in string.gmatch(fs.readFile("tests/fixtures/scrolls_spells.txt"), "[^\r\n]+") do
	table.insert(fixture, l)
end

local function words(l: string): { string }
	local out = {}
	for w in string.gmatch(l, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- the fixture's lines `keep` accepts
local function want(keep: (w: { string }) -> boolean): { string }
	local out = {}
	for _, l in fixture do
		if keep(words(l)) then
			table.insert(out, l)
		end
	end
	check(#out > 0, "no such lines in the fixture")
	return out
end

local function tags(...: string): (w: { string }) -> boolean
	local set = {}
	for _, t in { ... } do
		set[t] = true
	end
	return function(w)
		return set[w[1]] == true
	end
end

local function expect(wanted: { string }, got: { string }, what: string)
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
local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	return tostring(v)
end

local function line(...: any): string
	local parts = table.pack(...)
	local out = {}
	for i = 1, parts.n do
		out[i] = str(parts[i])
	end
	return table.concat(out, " ")
end

local function fb(x: number): number
	return (string.unpack("<i4", string.pack("<f", x)))
end

local function esc(s: string?): string
	if s == nil then
		return "null"
	end
	return (string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"))
end

local PKG = "com.shatteredpixel.shatteredpixeldungeon."

local function cname(cls: any): string
	return (string.gsub(Class.name(cls), "^com%.shatteredpixel%.shatteredpixeldungeon%.", ""))
end

local function classOf(name: string): any
	return Class.byName(PKG .. name) :: any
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
			-- an actor's id depends on how many actors were made before
			if k ~= "id" then
				table.insert(keys, k)
			end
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

-- a line whose last field is a save, with the save made canonical
local function canonLine(l: string): string
	local head, json = string.match(l, "^(%S+ %S+ %S+) (%{.*)$")
	if head == nil then
		head, json = string.match(l, "^(%S+ %S+) (%{.*)$")
	end
	if head == nil then
		return l
	end
	return head .. " " .. canon(J.Json.decode(json :: string))
end

local function canonLines(lines: { string }): { string }
	local out = {}
	for i, l in lines do
		out[i] = canonLine(l)
	end
	return out
end

-- ---------- the world: a hero with the oracle's recording sprite, no level, no scene ----------

local LOG: { string } = {}

local function fakeSprite(): any
	local s: any = { visible = false, alive = true }
	s.parent = Class.make(J.Group)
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

local hero: any = nil

local function newHero(pos: number): any
	local Actor = J.Actor
	Actor.clear()
	local h = Class.make(J.Hero)
	h.sprite = fakeSprite()
	h.pos = pos
	J.Dungeon.hero = h
	h.belongings.backpack.items:clear()
	Actor.add(h)
	hero = h
	return h
end

local function labels(seed: number)
	local Random = J.Random
	Random.pushGenerator(seed)
	J.Scroll.initLabels()
	J.Potion.initColors()
	Random.popGenerator()
end

-- the log since the last call, one EL line each, Badges' announcements left out as the oracle's
local function logTo(tag: string, out: { string })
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
		table.insert(out, line("EL", tag, esc(l)))
	end
	table.clear(LOG)
end

local listener = function(text: string): boolean
	table.insert(LOG, "glog " .. text)
	return false
end

-- runs a test in the oracle's world, and puts the statics back after
local function world(test: () -> ()): () -> ()
	return function()
		local Dungeon = J.Dungeon
		local saved = { hero = Dungeon.hero, level = Dungeon.level, depth = Dungeon.depth }
		J.Statistics.reset()
		J.Notes.reset()
		J.Badges.reset()
		Dungeon.challenges = 0
		Dungeon.depth = 1
		Dungeon.branch = 0
		J.GLog.update:add(listener)
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		Dungeon.hero, Dungeon.level, Dungeon.depth = saved.hero, saved.level, saved.depth
		Dungeon.challenges = 0
		J.Actor.clear()
		J.Random.resetGenerators()
		table.clear(LOG)
		if not ok then
			error(err, 0)
		end
	end
end

local tests = {}

local EXOTICS = {
	"items.scrolls.exotic.ScrollOfAntiMagic",
	"items.scrolls.exotic.ScrollOfChallenge",
	"items.scrolls.exotic.ScrollOfDivination",
	"items.scrolls.exotic.ScrollOfDread",
	"items.scrolls.exotic.ScrollOfEnchantment",
	"items.scrolls.exotic.ScrollOfForesight",
	"items.scrolls.exotic.ScrollOfMetamorphosis",
	"items.scrolls.exotic.ScrollOfMysticalEnergy",
	"items.scrolls.exotic.ScrollOfPassage",
	"items.scrolls.exotic.ScrollOfPrismaticImage",
	"items.scrolls.exotic.ScrollOfPsionicBlast",
	"items.scrolls.exotic.ScrollOfSirensSong",
}
local SPELLS = {
	"items.spells.BeaconOfReturning",
	"items.spells.CurseInfusion",
	"items.spells.MagicalInfusion",
	"items.spells.PhaseShift",
	"items.spells.ReclaimTrap",
	"items.spells.Recycle",
	"items.spells.SummonElemental",
	"items.spells.TelekineticGrab",
	"items.spells.UnstableSpell",
	"items.spells.WildEnergy",
}

local function append(out: { string }, more: { string })
	for _, l in more do
		table.insert(out, l)
	end
end

-- Java's String.join(",", list)
local function joined(list: any): string
	local out = {}
	for _, v in list do
		table.insert(out, v)
	end
	return table.concat(out, ",")
end

local function stat(it: any, state: string): { string }
	local c = cname(Class.of(it))
	local g = it:glowing()
	local b = Class.make(J.Bundle)
	b:put("item", it)
	return {
		line(
			"S",
			c,
			state,
			it:image(),
			it.icon,
			it.stackable,
			it:defaultAction(),
			it.unique,
			it.bones,
			it:isUpgradable(),
			it:isIdentified(),
			fb(it.talentFactor),
			fb(it.talentChance),
			it:value(),
			it:energyVal(),
			if g == nil then "-" else str(g.color) .. "/" .. str(fb(g.period))
		),
		line("SA", c, state, joined(it:actions(hero))),
		line("SN", c, state, esc(it:name())),
		line("SD", c, state, esc(it:desc())),
		line("SI", c, state, esc(it:info())),
		line("SB", c, state, b:toString()),
	}
end

local STAT = { S = true, SA = true, SN = true, SD = true, SI = true, SB = true }

local function statLines(states: { [string]: boolean }): (w: { string }) -> boolean
	return function(w)
		return STAT[w[1]] == true and states[w[3]] == true
	end
end

tests["ExoticScroll's maps hold the original's pairs in its order"] = function()
	local got = {}
	for k, v in J.ExoticScroll.regToExo do
		table.insert(got, line("RE", cname(k), cname(v)))
	end
	for k, v in J.ExoticScroll.exoToReg do
		table.insert(got, line("ER", cname(k), cname(v)))
	end
	expect(want(tags("RE", "ER")), got, "regToExo and exoToReg")
end

tests["every exotic scroll and spell has the original's fields, value, text and save"] = world(function()
	newHero(0)
	labels(6)
	local got = {}
	for _, n in EXOTICS do
		local it = Class.make(classOf(n))
		it:quantity(3)
		append(got, stat(it, "u"))
		it:identify()
		append(got, stat(it, "k"))
	end
	-- an anonymous exotic is always known
	labels(6)
	local anon = Class.make(J.ScrollOfDread)
	anon:anonymize()
	append(got, stat(anon, "a"))
	for _, n in SPELLS do
		local it = Class.make(classOf(n))
		it:quantity(3)
		append(got, stat(it, "k"))
	end
	expect(canonLines(want(statLines({ u = true, k = true, a = true }))), canonLines(got), "stats")

	local values = {}
	for _, n in SPELLS do
		for _, q in { 1, 2, 4, 5, 6, 7, 8, 11, 12, 13 } do
			local it = Class.make(classOf(n))
			it:quantity(q)
			table.insert(values, line("V", n, q, it:value(), it:energyVal()))
		end
	end
	for _, n in EXOTICS do
		local it = Class.make(classOf(n))
		it:quantity(2)
		table.insert(values, line("V", n, 2, it:value(), it:energyVal()))
	end
	expect(want(tags("V")), values, "values")
end)

local function bundleOf(it: any): any
	local b = Class.make(J.Bundle)
	b:put("item", it)
	return b
end

local function reread(b: any): any
	return J.Bundle.read(b:toString())
end

tests["the beacon's tracker, a reclaimed trap and the imbues read and save as the original's"] = world(function()
	local Buff = J.Buff
	local got = {}

	-- a beacon with its tracker on the hero
	newHero(0)
	local BeaconOfReturning = J.BeaconOfReturning
	local b = Class.make(BeaconOfReturning)
	hero.belongings.backpack.items:add(b)
	local t = Buff.affect(hero, BeaconOfReturning.BeaconTracker)
	t.returnDepth = 3
	t.returnBranch = 0
	t.returnPos = 77
	append(got, stat(b, "tracked"))
	local tb = Class.make(J.Bundle)
	tb:put("buff", t)
	table.insert(got, line("BB", "BeaconTracker", tb:toString()))
	local t2 = reread(tb):get("buff")
	table.insert(got, line("RT", "BeaconTracker", t2.returnDepth, t2.returnBranch, t2.returnPos))

	-- a pre-v3.3.0 beacon: the destination on the item
	newHero(0)
	local old = Class.make(BeaconOfReturning)
	old.returnDepth = 4
	old.returnBranch = 1
	old.returnPos = 12
	append(got, stat(old, "legacy"))
	local old2 = reread(bundleOf(old)):get("item")
	table.insert(got, line("RT", "BeaconOfReturning", old2.returnDepth, old2.returnBranch, old2.returnPos))
	local unset = reread(bundleOf(Class.make(BeaconOfReturning))):get("item")
	table.insert(got, line("RT", "BeaconOfReturning", unset.returnDepth, unset.returnBranch, unset.returnPos))

	-- a reclaim trap holding a trap
	newHero(0)
	local ReclaimTrap = J.ReclaimTrap
	local r = Class.make(ReclaimTrap)
	hero.belongings.backpack.items:add(r)
	local rt = Buff.affect(hero, ReclaimTrap.ReclaimedTrap)
	rt.trap = J.WornDartTrap
	append(got, stat(r, "trap"))
	local rb = Class.make(J.Bundle)
	rb:put("buff", rt)
	table.insert(got, line("BB", "ReclaimedTrap", rb:toString()))
	table.insert(got, line("RT", "ReclaimedTrap", cname(reread(rb):get("buff").trap)))

	-- a summon elemental imbued with each item, as a save brings it back
	newHero(0)
	for _, e in { "AllyNewBornElemental", "FireElemental", "FrostElemental", "ShockElemental", "ChaosElemental" } do
		local sb = bundleOf(Class.make(J.SummonElemental))
		sb:getBundle("item"):put("summon_class", "class " .. PKG .. "actors.mobs.Elemental$" .. e)
		append(got, stat(reread(sb):get("item"), e))
	end

	local states = {
		tracked = true,
		legacy = true,
		trap = true,
		AllyNewBornElemental = true,
		FireElemental = true,
		FrostElemental = true,
		ShockElemental = true,
		ChaosElemental = true,
	}
	local wanted = want(function(w)
		return statLines(states)(w) or w[1] == "BB" or w[1] == "RT"
	end)
	expect(canonLines(wanted), canonLines(got), "states")
end)

-- ---------- recipes ----------

local function of(cls: any, q: number): any
	local it = Class.make(cls)
	it:quantity(q)
	if Class.isA(it, J.Scroll) then
		it:identify()
	end
	return it
end

local function recipe(out: { string }, tag: string, spec: { any })
	local function ingredients(): any
		local ing = Class.make(J.ArrayList)
		for i = 1, #spec, 2 do
			ing:add(of(spec[i], spec[i + 1]))
		end
		return ing
	end
	local ing = ingredients()
	local found = J.Recipe.findRecipes(ing)
	for _, r in found do
		local s = r:sampleOutput(ing)
		table.insert(out, line("R", tag, cname(Class.of(r)), r:cost(ing), cname(Class.of(s)), s:quantity()))
	end
	if found:isEmpty() then
		table.insert(out, line("R", tag, "-"))
	end
	-- what brewing each match gives, and what is left of the ingredients
	for _, r in found do
		-- ScrollToStone's brew asks Game for the scene, as the oracle says
		if Class.of(r) == J.Scroll.ScrollToStone then
			continue
		end
		local fresh = ingredients()
		local o = r:brew(fresh)
		local left = {}
		for _, i in fresh do
			table.insert(left, str(i:quantity()) .. ",")
		end
		table.insert(out, line("RB", tag, cname(Class.of(r)), cname(Class.of(o)), o:quantity(), table.concat(left)))
	end
end

tests["the recipes match, cost and brew as the original's"] = world(function()
	newHero(0)
	labels(6)
	local got = {}
	for _, c in J.Generator.Category.SCROLL.classes do
		recipe(got, cname(c), { c, 1 })
		recipe(got, cname(c) .. "x2", { c, 2 })
	end
	for _, n in EXOTICS do
		recipe(got, n, { classOf(n), 1 })
	end
	recipe(got, "metal10", { J.LiquidMetal, 10 })
	recipe(got, "metal9", { J.LiquidMetal, 9 })
	recipe(got, "metal25", { J.LiquidMetal, 25 })
	recipe(got, "embers", { J.Embers, 1 })
	recipe(got, "curse", { J.ScrollOfRemoveCurse, 1, J.MetalShard, 1 })
	recipe(got, "reclaim", { J.ScrollOfMagicMapping, 1, J.MetalShard, 1 })
	recipe(got, "wild", { J.ScrollOfRecharging, 1, J.MetalShard, 1 })
	recipe(got, "wild2", { J.ScrollOfRecharging, 2, J.MetalShard, 3 })
	recipe(got, "shardfirst", { J.MetalShard, 1, J.ScrollOfRecharging, 1 })
	recipe(got, "unstable", { J.ScrollOfIdentify, 1, J.StoneOfBlink, 1 })
	recipe(got, "unstable_exo", { J.ScrollOfDivination, 1, J.StoneOfBlink, 1 })
	recipe(got, "unstable_rev", { J.StoneOfBlink, 2, J.ScrollOfTerror, 1 })
	recipe(got, "two_stones", { J.StoneOfBlink, 1, J.StoneOfBlink, 1 })
	recipe(got, "potion_stone", { J.PotionOfHealing, 1, J.StoneOfBlink, 1 })
	expect(want(tags("R", "RB")), got, "recipes")
end)

-- ---------- effects that need no level and no scene ----------

local function pack(): string
	local s = {}
	for _, i in hero.belongings.backpack.items do
		table.insert(s, cname(Class.of(i)) .. "x" .. str(i:quantity()) .. ",")
	end
	return table.concat(s)
end

local function elLines(prefix: string): (w: { string }) -> boolean
	return function(w)
		return w[1] == prefix or (w[1] == "EL" and string.sub(w[2], 1, #prefix) == prefix)
	end
end

tests["Recycle turns each kind of item into another under seeds, as the original"] = world(function()
	local Item, Random = J.Item, J.Random
	local sources = { J.ScrollOfIdentify, J.ScrollOfDivination, J.PotionOfHealing, J.Sungrass.Seed, J.StoneOfBlink }
	local got = {}
	for _, seed in { 1, 2, 3, 42, 77 } do
		for _, c in sources do
			newHero(0)
			labels(6)
			local rc = Class.make(J.Recycle)
			rc:quantity(2)
			hero.belongings.backpack.items:add(rc)
			local src = of(c, 1)
			hero.belongings.backpack.items:add(src)
			Item.curUser = hero
			Item.curItem = rc
			table.clear(LOG)
			Random.pushGenerator(seed)
			J.Generator.fullReset()
			local ok, err = pcall(rc.onItemSelected, rc, src)
			local endState = "ok"
			if not ok then
				check(string.find(tostring(err), "attempt to index nil", 1, true) ~= nil, tostring(err))
				endState = "npe"
			end
			local nextDraw = Random.Int(1000)
			Random.popGenerator()
			table.insert(got, line("RC", seed, cname(c), endState, nextDraw, pack()))
			logTo("RC" .. str(seed) .. cname(c), got)
		end
	end
	expect(want(elLines("RC")), got, "Recycle")
end)

tests["MagicalInfusion upgrades a weapon and a cursed armour as the original"] = world(function()
	local Random = J.Random
	local got = {}
	for _, seed in { 1, 5 } do
		newHero(0)
		J.Statistics.upgradesUsed = 0
		J.Item.curUser = hero
		local mi = Class.make(J.MagicalInfusion)
		local w = Class.make(J.WornShortsword)
		w:identify()
		local a = Class.make(J.ClothArmor)
		a:identify()
		a.cursed = true
		table.clear(LOG)
		Random.pushGenerator(seed)
		local rw = mi:upgradeItem(w)
		local ra = mi:upgradeItem(a)
		local nextDraw = Random.Int(1000)
		Random.popGenerator()
		table.insert(
			got,
			line(
				"MI",
				seed,
				cname(Class.of(rw)),
				rw:level(),
				rw.cursed,
				cname(Class.of(ra)),
				ra:level(),
				ra.cursed,
				J.Statistics.upgradesUsed,
				nextDraw
			)
		)
		logTo("MI" .. str(seed), got)
	end
	expect(want(elLines("MI")), got, "MagicalInfusion")
end)

tests["WildEnergy recharges the hero as the original"] = world(function()
	local Random, Item = J.Random, J.Item
	local got = {}
	for _, seed in { 1, 9 } do
		newHero(0)
		local we = Class.make(J.WildEnergy)
		we:quantity(2)
		hero.belongings.backpack.items:add(we)
		Item.curUser = hero
		Item.curItem = we
		table.clear(LOG)
		Random.pushGenerator(seed)
		we:affectTarget(nil, hero)
		local nextDraw = Random.Int(1000)
		Random.popGenerator()
		local rech = hero:buff(J.Recharging)
		local art = hero:buff(J.ArtifactRecharge)
		table.insert(
			got,
			line(
				"WE",
				seed,
				fb(rech:cooldown()),
				fb(art._left),
				art.ignoreHornOfPlenty,
				we:quantity(),
				fb(hero.time),
				nextDraw,
				pack()
			)
		)
		logTo("WE" .. str(seed), got)
	end
	expect(want(elLines("WE")), got, "WildEnergy")
end)

tests["BeaconOfReturning sets its beacon as the original"] = world(function()
	local Dungeon, Notes = J.Dungeon, J.Notes
	local got = {}
	newHero(55)
	Dungeon.depth = 2
	Dungeon.branch = 0
	Notes.reset()
	local b = Class.make(J.BeaconOfReturning)
	hero.belongings.backpack.items:add(b)
	J.Item.curUser = hero
	table.clear(LOG)
	b:setBeacon(hero)
	local Tracker = J.BeaconOfReturning.BeaconTracker
	local t = hero:buff(Tracker)
	local records = Notes.getRecords(Notes.LandmarkRecord):size()
	table.insert(got, line("BC", 1, t.returnDepth, t.returnBranch, t.returnPos, fb(hero.time), records))
	logTo("BC1", got)
	hero.pos = 60
	Dungeon.depth = 3
	b:setBeacon(hero)
	t = hero:buff(Tracker)
	records = Notes.getRecords(Notes.LandmarkRecord):size()
	table.insert(got, line("BC", 2, t.returnDepth, t.returnBranch, t.returnPos, fb(hero.time), records))
	logTo("BC2", got)
	append(got, stat(b, "set"))
	local wanted = want(function(w)
		return elLines("BC")(w) or (STAT[w[1]] == true and w[3] == "set")
	end)
	expect(canonLines(wanted), canonLines(got), "BeaconOfReturning")
end)

-- The package's classes have landed, so no module reaches one by name any more (J.opt, J.has, or a
-- local helper that wraps them, such as AntiMagic's add or Char's ref): each is a direct reference.
-- Recipe's tables name every recipe class, ported or not, and are not lookups of this kind.
local LOOKUPS = { opt = true, has = true, ref = true, add = true, get = true }
tests["no module reaches an exotic scroll or a spell by name"] = function()
	local names: { [string]: boolean } = {}
	for _, dir in { "src/shared/spd/items/scrolls/exotic", "src/shared/spd/items/spells" } do
		for _, f in fs.readDir(dir) do
			local n = string.match(f, "^(.+)%.luau$")
			if n then
				names[n] = true
			end
		end
	end
	check(names.ScrollOfPsionicBlast and names.PhaseShift, "the package's modules are listed")
	local found: { string } = {}
	local function scan(dir: string)
		for _, f in fs.readDir(dir) do
			local p = dir .. "/" .. f
			if fs.isDir(p) then
				scan(p)
			elseif string.match(f, "%.luau$") then
				local ln = 0
				for l in string.gmatch(fs.readFile(p), "([^\n]*)\n?") do
					ln += 1
					for fn, q in string.gmatch(l, '(%w+)%(%s*"([%w%$]+)"') do
						local outer = string.match(q, "^([^%$]+)")
						if outer and names[outer] and LOOKUPS[fn] then
							table.insert(found, `{p}:{ln}: "{q}"`)
						end
					end
				end
			end
		end
	end
	scan("src/shared/spd")
	check(#found == 0, "reached by name:\n" .. table.concat(found, "\n"))
end

return tests
