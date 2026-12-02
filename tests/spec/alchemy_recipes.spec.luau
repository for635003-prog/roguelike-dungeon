-- The recipes nested in other packages' items, which waited on Recipe: StewedMeat.oneMeat, twoMeat
-- and threeMeat, MeatPie.Recipe, Blandfruit.CookFruit, Bomb.EnhanceBomb, Potion.SeedToPotion and
-- Scroll.ScrollToStone give the original's results: every AF and AB line of
-- tests/fixtures/trinkets_misc.txt, printed by tools/oracle/TrinketsMiscOracle.java (its alchemy())
-- from the original compiled headless, is rebuilt here from the same calls on the port. Through
-- Recipe.findRecipes where no recipe that is not ported yet takes the same ingredients; called
-- directly where one does (ExoticScroll.ScrollToExotic takes every scroll, and is not ported).
-- Each recipe's test, cost, sample and brew run under a fixed seed, and the ingredients, the
-- COOKING_HP count and the generator's next draw are compared after the brew.
--
-- SeedToPotion's sample is an anonymous WndBag.Placeholder in the original and, until the windows
-- package is ported, an Item with the Placeholder's methods here (docs/PORTING.md section 9): both
-- print as "placeholder", and their name and identified state are compared.
local A = require("../lib/tm_world")
local J, Class = A.J, A.Class
local line, oname = A.line, A.oname
local want, expect, world = A.want, A.expect, A.world

local tests = {}

-- an item's class (a WndBag.Placeholder as "placeholder"), quantity, name, identified, and a
-- blandfruit's potion
local function alchemyState(i: any): string
	if i == nil then
		return "-"
	end
	local placeholder = Class.of(i) == J.Item or (J.has("WndBag") and Class.isA(i, J.WndBag.Placeholder))
	local cls = if placeholder then "placeholder" else oname(i)
	local potion = if Class.isA(i, J.Blandfruit) then "/" .. oname(i.potionAttrib) else ""
	return cls .. potion .. ":" .. i:quantity() .. ":" .. i:name() .. ":" .. tostring(i:isIdentified())
end

-- test, cost, sample and brew under `seed`, then every ingredient after the brew
local function alchemyLine(got: { string }, tag: string, seed: number, r: any, ing: any)
	local Random = J.Random
	Random.pushGenerator(seed)
	local test = r:testIngredients(ing)
	local cost = r:cost(ing)
	local sample = alchemyState(r:sampleOutput(ing))
	local brewed = alchemyState(r:brew(ing))
	local after = ""
	for _, i in ing do
		after ..= alchemyState(i) .. ","
	end
	table.insert(
		got,
		line(
			"AB",
			tag,
			oname(r),
			test,
			cost,
			sample,
			brewed,
			after,
			J.Dungeon.LimitedDrops.COOKING_HP.count,
			Random.Int(1000)
		)
	)
	Random.popGenerator()
	A.log("ab" .. tag, got)
end

local function list(...: any): any
	local ing = Class.make(J.ArrayList)
	for _, i in { ... } do
		ing:add(i)
	end
	return ing
end

local function find(got: { string }, tag: string, seed: number, ...: any)
	world()
	local ing = list(...)
	local found = J.Recipe.findRecipes(ing)
	local names = ""
	for _, r in found do
		names ..= oname(r) .. ","
	end
	table.insert(got, line("AF", tag, names))
	for _, r in found do
		alchemyLine(got, tag, seed, r, ing)
	end
end

local function direct(got: { string }, tag: string, seed: number, r: any, ...: any)
	world()
	alchemyLine(got, tag, seed, r, list(...))
end

local function make(name: string, quantity: number?): any
	local i = Class.make(J[name])
	if quantity ~= nil then
		i:quantity(quantity)
	end
	return i
end

local function seed(plant: string): any
	return Class.make(J[plant].Seed)
end

tests["the recipes nested in food, bombs, potions and scrolls"] = A.env(function()
	local got = {}
	world()
	A.gems(6)

	find(got, "m1", 1, make("MysteryMeat"))
	find(got, "m1q3", 2, make("MysteryMeat", 3))
	find(got, "m2", 3, make("MysteryMeat"), make("MysteryMeat"))
	find(got, "m2q", 4, make("MysteryMeat", 2), make("StewedMeat"))
	find(got, "m3", 5, make("MysteryMeat"), make("MysteryMeat"), make("MysteryMeat"))
	find(got, "pie", 6, make("Pasty"), make("Food"), make("MysteryMeat"))
	find(got, "pie2", 7, make("Food"), make("StewedMeat"), make("PhantomMeat"))
	find(got, "pie3", 8, make("Pasty"), make("FrozenCarpaccio"), make("Food"))
	find(got, "nopie", 9, make("SmallRation"), make("Pasty"), make("ChargrilledMeat"))
	find(got, "fruit", 10, make("Blandfruit"), seed("Sungrass"))
	find(got, "fruitr", 11, seed("Rotberry"), make("Blandfruit"))
	local cooked = make("Blandfruit")
	cooked:cook(seed("Icecap"))
	find(got, "fruitc", 12, cooked, seed("Sungrass"))
	find(got, "bombg", 13, make("Bomb"), make("GooBlob"))
	find(got, "bombm", 14, make("MetalShard"), make("Bomb"))
	find(got, "bombx", 15, make("Bomb"), make("MysteryMeat"))
	local frost = make("PotionOfFrost")
	frost:identify()
	find(got, "bombp", 16, make("Bomb"), frost)
	find(got, "seeds", 17, seed("Sungrass"), seed("Sungrass"), seed("Sungrass"))
	for s = 0, 3 do
		find(got, "seeds2-" .. s, 20 + s, seed("Sungrass"), seed("Rotberry"), seed("Sungrass"))
		find(got, "seeds3-" .. s, 30 + s, seed("Rotberry"), seed("Icecap"), seed("Fadeleaf"))
	end
	J.Dungeon.LimitedDrops.COOKING_HP.count = 3
	for s = 0, 2 do
		find(got, "seedshp-" .. s, 40 + s, seed("Sungrass"), seed("Sungrass"), seed("Sungrass"))
	end

	direct(got, "stone-u", 50, Class.make(J.Scroll.ScrollToStone), make("ScrollOfUpgrade"))
	local known = make("ScrollOfIdentify")
	known:identify()
	direct(got, "stone-k", 51, Class.make(J.Scroll.ScrollToStone), known)
	direct(got, "stone-2", 52, Class.make(J.Scroll.ScrollToStone), make("ScrollOfTerror", 2))
	direct(got, "stone-n", 53, Class.make(J.Scroll.ScrollToStone), make("MysteryMeat"))
	direct(got, "stone-two", 54, Class.make(J.Scroll.ScrollToStone), make("ScrollOfRage"), make("ScrollOfRage"))
	direct(got, "seed-two", 55, Class.make(J.Potion.SeedToPotion), seed("Sungrass"), seed("Sungrass"))
	direct(got, "fruit-0", 56, Class.make(J.Blandfruit.CookFruit), make("Blandfruit", 0), seed("Sungrass"))
	direct(got, "bomb-u", 57, Class.make(J.Bomb.EnhanceBomb), make("Bomb"), make("PotionOfFrost"))

	expect(want({ "AF", "AB" }, { "ab" }), got, "alchemy")
end)

return tests
