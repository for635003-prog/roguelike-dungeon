-- The food gives the original's results: every F*, P* and B* line of
-- tests/fixtures/rings_food_bombs.txt, printed by tools/oracle/RingsFoodBombsOracle.java from the
-- original compiled headless (bash tools/oracle/run-rings-food-bombs.sh), is rebuilt here from the
-- same calls on the port: every food's energy, fields, value, text and save; MysteryMeat's
-- PlaceHolder and the two cook()s; eating every food under five seeds (the hunger it leaves, HP,
-- the stack, the time spent, Statistics.foodEaten, the buffs and the log); berries eaten three
-- times (the second and third drop a seed: the heap has no sprite headless, so both sides stop
-- there, EX); the no food challenge; MysteryMeat's, FrozenCarpaccio's and PhantomMeat's effects
-- by themselves; Pasty under each of the ten holidays (its image, name, energy and what eating it
-- does, the charmed enemy on PRIDE); Blandfruit raw and imbued with each of the twelve potions
-- (text, glow, save read back).
--
-- The world is tests/lib/rfb_world.luau's. Each case sets the holiday through Holiday's cache, as
-- the oracle does, and ItemSprite.Glowing is a fake that keeps its colour, as the original's does.
local A = require("../lib/rfb_world")
local J, Class = A.J, A.Class
local line, fb, esc, cname, oname = A.line, A.fb, A.esc, A.cname, A.oname
local want, expect, canonLines, world, gems = A.want, A.expect, A.canonLines, A.world, A.gems

local tests = {}

-- the lines that do not match a pattern
local function without(lines: { string }, pattern: string): { string }
	local out = {}
	for _, l in lines do
		if not string.find(l, pattern) then
			table.insert(out, l)
		end
	end
	return out
end

local FOODS = {
	"Food",
	"Pasty",
	"Pasty$FishLeftover",
	"MysteryMeat",
	"MysteryMeat$PlaceHolder",
	"ChargrilledMeat",
	"FrozenCarpaccio",
	"SmallRation",
	"Berry",
	"StewedMeat",
	"MeatPie",
	"PhantomMeat",
	"SupplyRation",
	"Blandfruit",
	"Blandfruit$Chunks",
}

local function foodClass(n: string): any
	local outer, inner = string.match(n, "^([^%$]+)%$?(.*)$")
	local c = J[outer :: string]
	if inner ~= "" then
		c = c[inner]
	end
	return c
end

local function itemLines(got: { string }, tag: string, it: any, c: string, st: string)
	table.insert(
		got,
		line(
			tag .. "S",
			c,
			st,
			it:image(),
			it.stackable,
			it.bones,
			it:isUpgradable(),
			it:isIdentified(),
			it:defaultAction(),
			A.joined(it:actions(A.hero)),
			it:value(),
			it:quantity()
		)
	)
	table.insert(got, line(tag .. "N", c, st, esc(it:name())))
	table.insert(got, line(tag .. "T", c, st, esc(it:title())))
	table.insert(got, line(tag .. "D", c, st, esc(it:desc())))
	table.insert(got, line(tag .. "I", c, st, esc(it:info())))
	table.insert(got, line(tag .. "B", c, st, A.bundleOf(it)))
end

tests["every food: energy, fields, value, text and save"] = A.env(function()
	local got = {}
	world()
	gems(6)
	for _, n in FOODS do
		local cl = foodClass(n)
		local f = Class.make(cl)
		table.insert(got, line("FE0", cname(cl), fb(f.energy)))
		f:quantity(3)
		itemLines(got, "F", f, cname(cl), "q3")
	end
	local ph = Class.make(J.MysteryMeat.PlaceHolder)
	table.insert(
		got,
		line(
			"FP",
			ph:isSimilar(Class.make(J.MysteryMeat)),
			ph:isSimilar(Class.make(J.StewedMeat)),
			ph:isSimilar(Class.make(J.ChargrilledMeat)),
			ph:isSimilar(Class.make(J.FrozenCarpaccio)),
			ph:isSimilar(Class.make(J.Food)),
			ph:isSimilar(Class.make(J.Pasty))
		)
	)
	local meat = Class.make(J.MysteryMeat)
	meat:quantity(4)
	local steak = J.ChargrilledMeat.cook(5)
	local carp = J.FrozenCarpaccio.cook(meat)
	table.insert(got, line("FC", oname(steak), steak:quantity(), oname(carp), carp:quantity()))
	expect(canonLines(want({ "FE0", "FS", "FN", "FT", "FD", "FI", "FB", "FP", "FC" })), canonLines(got), "food stats")
end)

local function buffs(ch: any): string
	local out = {}
	for _, b in ch:buffs() do
		local n = string.match(Class.name(Class.of(b)), "([^%.]+)$")
		table.insert(out, n .. ":" .. A.str(fb(b:cooldown())))
	end
	return if #out == 0 then "-" else table.concat(out, ",")
end

local function eatLine(got: { string }, tag: string, f: any)
	local hero = A.hero
	local h = hero:buff(J.Hunger)
	table.insert(
		got,
		line(
			"FX",
			tag,
			if h == nil then "-" else A.str(fb(h.level)),
			hero.HP,
			hero.HT,
			f:quantity(),
			hero.belongings.backpack.items:contains(f),
			fb(hero:cooldown()),
			J.Statistics.foodEaten,
			buffs(hero),
			hero.belongings.backpack.items:size()
		)
	)
	-- each buff's state: what eating passed to it (WellFed's reset, Poison's, Barkskin's, Barrier's amounts)
	for _, b in hero:buffs() do
		local n = string.match(Class.name(Class.of(b)), "([^%.]+)$")
		table.insert(got, line("FY", tag, n, A.bundleOf(b)))
	end
	A.log(tag, got)
end

local function eat(got: { string }, cl: any, seed: number, tag: string): any
	local hero = A.hero
	local f = Class.make(cl)
	f:quantity(2)
	hero.belongings.backpack.items:add(f)
	J.Random.pushGenerator(seed)
	local ok = pcall(function()
		f:execute(hero, J.Food.AC_EAT)
	end)
	if not ok then
		table.insert(got, line("FX", tag, "EX"))
	end
	J.Random.popGenerator()
	eatLine(got, tag, f)
	return f
end

local function foodWorld()
	world()
	gems(6)
	local hero = A.hero
	hero.HP = 10
	hero.HT = 40
	hero.lvl = 3
	local h = J.Buff.affect(hero, J.Hunger)
	h.level = 260
end

tests["eating every food, berries, the no food challenge, the meat effects"] = A.env(function()
	local got = {}
	for _, n in FOODS do
		if n == "MysteryMeat$PlaceHolder" or n == "Blandfruit" then
			continue
		end
		local cl = foodClass(n)
		for seed = 0, 4 do
			foodWorld()
			eat(got, cl, seed, cname(cl) .. "/" .. seed)
		end
	end
	for seed = 0, 2 do
		foodWorld()
		for k = 0, 2 do
			eat(got, J.Berry, seed, "berry/" .. seed .. "/" .. k)
		end
		local hs = A.level.heaps:valueList()
		table.insert(got, line("FH", seed, hs:size(), if hs:size() > 0 then oname(hs:get(0):peek()) else "-"))
	end
	-- one berry, then a revive: the seed counter persists (revivePersists)
	foodWorld()
	eat(got, J.Berry, 0, "berry-live")
	A.hero:live()
	local sc = A.hero:buff(J.Berry.SeedCounter)
	table.insert(got, line("FL", if sc == nil then "-" else A.str(fb(sc:count())), buffs(A.hero)))
	foodWorld()
	J.Dungeon.challenges = J.Challenges.NO_FOOD
	eat(got, J.Food, 0, "nofood")
	eat(got, J.Pasty, 0, "nofood-pasty")
	J.Dungeon.challenges = 0
	-- 30 seeds, so that every one of MysteryMeat's cases (Poison's among them) comes up
	for seed = 0, 29 do
		foodWorld()
		J.Random.pushGenerator(seed)
		J.MysteryMeat.effect(A.hero)
		J.FrozenCarpaccio.effect(A.hero)
		J.Random.popGenerator()
		eatLine(got, "effects/" .. seed, Class.make(J.Food))
	end
	foodWorld()
	J.PhantomMeat.effect(A.hero)
	eatLine(got, "phantom", Class.make(J.Food))
	expect(
		canonLines(
			without(
				want({ "FX", "FY", "FH", "FL" }, { "items.food", "berry", "nofood", "effects", "phantom" }),
				"^F[XY] pasty"
			)
		),
		canonLines(got),
		"eating"
	)
end)

local HOLIDAYS = {
	"NONE",
	"LUNAR_NEW_YEAR",
	"APRIL_FOOLS",
	"EASTER",
	"PRIDE",
	"SHATTEREDPD_BIRTHDAY",
	"HALLOWEEN",
	"PD_BIRTHDAY",
	"WINTER_HOLIDAYS",
	"NEW_YEARS",
}

tests["Pasty under every holiday"] = A.env(function()
	local got = {}
	-- the holiday Holiday's cache holds, set as the oracle sets it
	local function setHoliday(name: string)
		J.Holiday.cached = J.Holiday[name]
	end
	local ok, err = pcall(function()
		-- the original's text; this game's own birthday cake text is checked after the loop
		J.Rebrand.ON = false
		for _, hd in HOLIDAYS do
			foodWorld()
			setHoliday(hd)
			local hero = A.hero
			local p = Class.make(J.Pasty)
			itemLines(got, "P", p, hd, "-")
			table.insert(got, line("PE", hd, fb(p.energy)))
			if hd == "PRIDE" then
				local e = A.tchar(J.Char.Alignment.ENEMY, hero.pos - 1)
				table.insert(got, line("PC", "enemy", e:id()))
			end
			J.Random.pushGenerator(3)
			local okEat = pcall(function()
				p:quantity(2)
				hero.belongings.backpack.items:add(p)
				p:execute(hero, J.Food.AC_EAT)
			end)
			if not okEat then
				table.insert(got, line("PX", hd, "EX"))
			end
			J.Random.popGenerator()
			eatLine(got, "pasty/" .. hd, p)
			for _, ch in J.Actor.chars() do
				if ch ~= hero then
					table.insert(got, line("PC", hd, buffs(ch)))
				end
			end
			table.insert(got, line("PL", hd, hero.exp, hero.lvl, fb(p.energy), hero.belongings.backpack.items:size()))
		end
		-- with 120 HT the NEW_YEARS shield is HT/10, above its minimum of 5
		foodWorld()
		local hero = A.hero
		hero.HT = 120
		setHoliday("NEW_YEARS")
		local ph = Class.make(J.Pasty)
		ph:quantity(2)
		hero.belongings.backpack.items:add(ph)
		J.Random.pushGenerator(3)
		ph:execute(hero, J.Food.AC_EAT)
		J.Random.popGenerator()
		eatLine(got, "pasty-ht/NEW_YEARS", ph)

		-- this game's own name (docs/PORTING.md section 9): the birthday cake names the original as
		-- the game this one is based on; every other line above is unchanged by it
		J.Rebrand.ON = true
		setHoliday("SHATTEREDPD_BIRTHDAY")
		local cake = Class.make(J.Pasty)
		local desc = J.Rebrand.TEXTS["items.food.pasty.shattered_desc"]
		if cake:desc() ~= desc or cake:info() ~= desc then
			error("the birthday cake reads: " .. cake:desc())
		end
	end)
	J.Rebrand.ON = true
	J.Holiday.clearCachedHoliday()
	if not ok then
		error(err, 0)
	end
	expect(
		canonLines(
			without(
				without(
					want({ "PS", "PN", "PT", "PD", "PI", "PB", "PE", "PC", "PX", "PL", "FX", "FY" }, { "pasty" }),
					"^F[XY] [^p]"
				),
				"^F[XY] ph"
			)
		),
		canonLines(got),
		"pasty"
	)
end)

local POTIONS = {
	"PotionOfHealing",
	"PotionOfStrength",
	"PotionOfParalyticGas",
	"PotionOfInvisibility",
	"PotionOfLiquidFlame",
	"PotionOfFrost",
	"PotionOfMindVision",
	"PotionOfToxicGas",
	"PotionOfLevitation",
	"PotionOfPurity",
	"PotionOfExperience",
	"PotionOfHaste",
}

tests["Blandfruit raw and with every potion"] = A.env(function()
	local got = {}
	-- ItemSprite.Glowing keeps its colour, as the original's does
	local Glowing: any = {}
	Glowing.__index = Glowing
	function Glowing:init(color: number)
		self.color = color
	end
	local put = A.fake("ItemSprite", { Glowing = Glowing })
	local ok, err = pcall(function()
		foodWorld()
		local hero = A.hero
		local raw = Class.make(J.Blandfruit)
		hero.belongings.backpack.items:add(raw)
		raw:execute(hero, J.Food.AC_EAT)
		A.log("bland-raw", got)
		table.insert(
			got,
			line("BF", "raw", raw:quantity(), hero.belongings.backpack.items:contains(raw), raw:glowing() == nil)
		)
		for _, pn in POTIONS do
			foodWorld()
			local pc = J[pn]
			local b = Class.make(J.Blandfruit)
			b:imbuePotion(Class.make(pc))
			itemLines(got, "B", b, cname(pc), "-")
			table.insert(
				got,
				line(
					"BG",
					cname(pc),
					if b:glowing() == nil then "-" else string.format("%x", b:glowing().color),
					b.potionAttrib:image(),
					b.potionAttrib:isKnown()
				)
			)
			local bd = Class.make(J.Bundle)
			bd:put("item", b)
			local back = A.reread(bd):get("item")
			table.insert(
				got,
				line(
					"BR",
					cname(pc),
					oname(back.potionAttrib),
					back:isSimilar(b),
					back:isSimilar(Class.make(J.Blandfruit)),
					back:name() == b:name()
				)
			)
		end
	end)
	put()
	if not ok then
		error(err, 0)
	end
	expect(
		canonLines(want({ "BF", "BS", "BN", "BT", "BD", "BI", "BB", "BG", "BR" }, { "bland" })),
		canonLines(got),
		"blandfruit"
	)
end)

tests.__cleanup = A.cleanup

return tests
