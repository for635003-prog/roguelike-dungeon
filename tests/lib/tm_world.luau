-- The fixture of tools/oracle/TrinketsMiscOracle.java (tests/fixtures/trinkets_misc.txt) and its
-- world, for tests/spec/trinkets.spec.luau and misc_items.spec.luau. The world is
-- RingsFoodBombsOracle's (tests/lib/rfb_world.luau: the 16x16 sewer level, the hero with the
-- recording sprite, the TChars, the view fakes), with the run's seed, energy and gold at 0 and
-- WondrousResin.forcePositive off, as the oracle's world() has them.
local fs = require("@lune/fs")
local A = require("./rfb_world")
local J = A.J

local M = setmetatable({}, { __index = A })

local fixture: { string } = {}
for l in string.gmatch(fs.readFile("tests/fixtures/trinkets_misc.txt"), "[^\r\n]+") do
	table.insert(fixture, l)
end
M.fixture = fixture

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
	A.check(#out > 0, "no " .. table.concat(tags, ",") .. " lines in the fixture")
	return out
end

-- as want, with EL lines whose second word is exactly one of `els`
function M.wantExact(tags: { string }, els: { string }): { string }
	local set, elSet = {}, {}
	for _, t in tags do
		set[t] = true
	end
	for _, e in els do
		elSet[e] = true
	end
	local out = {}
	for _, l in fixture do
		local tag, second = string.match(l, "^(%S+) (%S+)")
		if set[tag] or (tag == "EL" and elSet[second]) then
			table.insert(out, l)
		end
	end
	A.check(#out > 0, "no " .. table.concat(tags, ",") .. " lines in the fixture")
	return out
end

-- the oracle's world()
function M.world()
	A.world()
	local Dungeon = J.Dungeon
	Dungeon.seed = 0
	Dungeon.energy = 0
	Dungeon.gold = 0
	J.WondrousResin.forcePositive = false
end

-- the hero sees every cell
function M.seeAll()
	local level = A.level
	for i = 0, level:length() - 1 do
		level.heroFOV[i] = true
	end
end

function M.hold(item: any)
	A.hero.belongings.backpack.items:add(item)
end

function M.itemState(i: any): string
	if i == nil then
		return "-"
	end
	return (string.gsub(A.line(A.oname(i), i:quantity(), i:level(), i.levelKnown, i.cursed), " ", ":"))
end

function M.heroState(): string
	local hero = A.hero
	local Dungeon = J.Dungeon
	return string.format(
		"%d/%d:%d:%d:%d:%d:%d",
		hero.HP,
		hero.HT,
		A.fb(hero:cooldown()),
		Dungeon.energy,
		Dungeon.gold,
		hero.belongings.backpack.items:size(),
		hero.viewDistance
	)
end

return M
