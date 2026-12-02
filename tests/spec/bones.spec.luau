-- Bones.leave keeps the item the original keeps for a dying hero: every line of
-- tests/fixtures/bones.txt, printed by tools/oracle/BonesOracle.java from the original built
-- headless (bash tools/oracle/run-bones.sh), is rebuilt here from the same equipment, quick slots,
-- backpack and seed, in an unseeded, non-daily run.
--
-- Hero and Belongings are not ported yet. The hero here carries belongings shaped as
-- docs/PORTING.md requires of their port: Belongings' fields weapon, armor, artifact, misc, ring and
-- secondWep share their names with its getter methods, so the fields are `_weapon` ... `_secondWep`
-- and `weapon()` ... `secondWep()` are Belongings.java's getters (nil while the inventory is lost,
-- unless the item is kept through it). Bones.java reads the raw fields: in the "lost" case every
-- getter gives nil and the equipped items are still left, as in the original.
-- Artifact and Ring are not ported either: their slots hold KindofMisc objects, which give Bones
-- what the original's `new Artifact()` and `new Ring()` give it (bones from EquipableItem, level 0).
--
-- Dungeon, Bundle and FileUtils are faked for each test and put back after: the run state Bones
-- reads, and a bundle that keeps the values Bones puts, so the kept item is compared by identity
-- (the oracle reads Bones' private static `item`).
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function fake(name: string, value: any): () -> ()
	local before = rawget(J, name)
	rawset(J, name, value)
	return function()
		rawset(J, name, before)
	end
end

-- ---------- the fixture ----------

-- "B <case> <seed> <item> <quantity> <next>" lines, by case
local fixture: { [string]: { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/bones.txt"), "[^\r\n]+") do
	local c = string.match(line, "^B (%S+) ")
	check(c ~= nil, "not a fixture line: " .. line)
	local list = fixture[c :: string]
	if list == nil then
		list = {}
		fixture[c :: string] = list
	end
	table.insert(list, line)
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

-- ---------- the hero ----------

local SLOTS = { "weapon", "armor", "artifact", "misc", "ring", "secondWep" }

-- Belongings as its port has it (see the header): the equipped items in `_weapon` ... `_secondWep`,
-- Belongings.java's getters under the plain names, and the backpack, a Bag
local function belongings(): any
	local b: any = { lostInvent = false, backpack = Class.make(J.Bag) }
	function b:lostInventory(val: boolean?): any
		if val == nil then
			return self.lostInvent
		end
		self.lostInvent = val
		return nil
	end
	for _, slot in SLOTS do
		local field = "_" .. slot
		b[slot] = function(self: any): any
			local item = self[field]
			if not self:lostInventory() or (item ~= nil and item:keptThroughLostInventory()) then
				return item
			else
				return nil
			end
		end
	end
	return b
end

-- the hero of a case, its items labelled as BonesOracle.equip labels them
local function equip(c: string, quickslot: any): (any, { [any]: string })
	local labels: { [any]: string } = {}
	local function label(name: string, item: any): any
		labels[item] = name
		return item
	end
	local function weapon(name: string, level: number): any
		local w = Class.make(J.MeleeWeapon)
		w:level(level)
		return label(name, w)
	end
	local function food(name: string, quantity: number): any
		local f = Class.make(J.Food)
		f:quantity(quantity)
		return label(name, f)
	end

	local hero: any = { belongings = belongings() }
	local b = hero.belongings
	quickslot:reset()
	if c == "full" or c == "lost" then
		b._weapon = weapon("weapon", 1)
		b._armor = label("armor", Class.make(J.Armor, 2))
		b._artifact = label("artifact", Class.make(J.KindofMisc))
		b._misc = label("misc", Class.make(J.KindofMisc))
		b._ring = label("ring", Class.make(J.KindofMisc))
		local ration = food("food", 3)
		local sword = label("sword", Class.make(J.WornShortsword))
		b.backpack.items:add(ration)
		b.backpack.items:add(weapon("packWeapon", 3))
		b.backpack.items:add(label("cloth", Class.make(J.ClothArmor)))
		b.backpack.items:add(sword)
		quickslot:setSlot(0, ration)
		quickslot:setSlot(2, sword)
		quickslot:setSlot(4, food("emptyFood", 0))
		if c == "lost" then
			b:lostInventory(true)
		end
	elseif c == "champion" then
		b._weapon = weapon("weapon", 1)
		b._secondWep = weapon("secondWep", 2)
		b.backpack.items:add(food("food", 5))
	elseif c == "championWeaker" then
		b._weapon = weapon("weapon", 3)
		b._secondWep = weapon("secondWep", 1)
		b.backpack.items:add(food("food", 5))
	elseif c == "secondOnly" then
		b._secondWep = weapon("secondWep", 0)
	elseif c == "kit" then
		b._weapon = label("weapon", Class.make(J.WornShortsword))
		b._armor = label("armor", Class.make(J.ClothArmor))
		b.backpack.items:add(food("food", 2))
		b.backpack.items:add(weapon("packWeapon", 0))
	else
		error("no case " .. c)
	end
	return hero, labels
end

-- ---------- Bones.leave on the port ----------

-- a Bundle that keeps what is put in it
local KeptBundle = {}
KeptBundle.__index = KeptBundle
function KeptBundle:put(key: string, value: any)
	rawset(self, key, value)
end

local function leave(c: string): { string }
	local quickslot = Class.make(J.QuickSlot)
	local Dungeon: any = {
		daily = false,
		customSeedText = "",
		depth = 1,
		branch = 0,
		hero = nil,
		quickslot = quickslot,
	}
	local saved: any = nil
	local puts = {
		fake("Dungeon", Dungeon),
		fake("Bundle", KeptBundle),
		fake("FileUtils", {
			bundleToFile = function(name: string, bundle: any)
				check(name == "bones.dat", "saved to " .. name)
				saved = bundle
			end,
		}),
	}
	local Statistics = J.Statistics
	local deepest = Statistics.deepestFloor
	Statistics.deepestFloor = 1

	local got = {}
	local ok, err = pcall(function()
		for seed = 1, #fixture[c] do
			local hero, labels = equip(c, quickslot)
			Dungeon.hero = hero
			saved = nil
			J.Random.pushGenerator(seed)
			J.Bones.leave()
			local nxt = J.Random.Int()
			J.Random.popGenerator()
			check(saved ~= nil, "Bones.leave saved no bundle")
			local item = saved.item
			local name = if item == nil then "null" else labels[item] or "?"
			local quantity = if item == nil then "-" else string.format("%d", item:quantity())
			table.insert(got, `B {c} {seed} {name} {quantity} {string.format("%d", nxt)}`)
		end
	end)

	Statistics.deepestFloor = deepest
	for i = #puts, 1, -1 do
		puts[i]()
	end
	J.Random.resetGenerators()
	if not ok then
		error(err, 0)
	end
	return got
end

local tests = {}

for _, c in { "full", "lost", "champion", "championWeaker", "secondOnly", "kit" } do
	tests["leave keeps the original's item: " .. c] = function()
		check(fixture[c] ~= nil, "no " .. c .. " lines in the fixture")
		expect(fixture[c], leave(c), c)
	end
end

return tests
