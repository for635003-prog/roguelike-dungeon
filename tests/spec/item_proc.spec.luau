-- The item calls the review of the items base (#57) found stopping on classes that are not ported:
-- Weapon.proc and Armor.proc (the Cleric's and the Duelist's buffs, which a hero with none of
-- them skips, ported or not), Heap's effects (the view
-- classes), and Item.classFor with a simple name another class has (the buff Corrosion beside the
-- armor curse). Each gives the original's result: tests/fixtures/item_proc.txt, printed by
-- tools/oracle/ItemProcOracle.java from the original built headless.
--
-- What the oracle cannot reach headless: Heap.burnFX and evaporateFX need GameScene.emitter(),
-- which is null with no scene, so the original's burn runs out of the hero's view there; the port's
-- runs in view with a GameScene made without create() up (tests/lib/no_scene.luau), and the contents must still match, as the effects change nothing in the heap. A
-- hero attacker or defender (identification through Talent), a missile weapon (MissileWeapon.proc
-- asks Talent first) and a haunted heap (Wraith) wait for the hero and the mobs.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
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

local fixture: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/item_proc.txt"), "[^\r\n]+") do
	local w = {}
	for t in string.gmatch(line, "%S+") do
		table.insert(w, t)
	end
	fixture[w[1]] = fixture[w[1]] or {}
	table.insert(fixture[w[1]], w)
end

local PKG = "com.shatteredpixel.shatteredpixeldungeon."

-- a char as Weapon.proc and Armor.proc ask about it: no buffs, alive
local function char(alignment: any): any
	return {
		alignment = alignment,
		pos = 0,
		buff = function()
			return nil
		end,
		isAlive = function()
			return true
		end,
	}
end

-- runs test with Dungeon faked (a hero with no buffs, and a level), and puts it back after
local function world(test: (Dungeon: any) -> ()): () -> ()
	return function()
		local Dungeon: any = {
			hero = char(J.Char.Alignment.ALLY),
			depth = 1,
			isChallenged = function()
				return false
			end,
		}
		local put = fake("Dungeon", Dungeon)
		local ok, err = pcall(test, Dungeon)
		put()
		if not ok then
			error(err, 0)
		end
	end
end

local function num(s: string): number
	return assert(tonumber(s), s)
end

return {
	["Weapon.proc returns the original's damage with no hero buff involved"] = world(function()
		local rows = fixture.W
		check(rows ~= nil and #rows == 4, "fixture W")
		for _, w in rows do
			local weapon = Class.make(J.WornShortsword)
			local ok, r = pcall(function()
				return weapon:proc(char(J.Char.Alignment.ENEMY), char(J.Char.Alignment.ENEMY), num(w[2]))
			end)
			check(ok, "Weapon.proc failed: " .. tostring(r))
			check(r == num(w[3]), `proc({w[2]}) gave {r}, the original {w[3]}`)
			check(weapon.usesLeftToID == num(w[4]), `usesLeftToID {weapon.usesLeftToID}, the original {w[4]}`)
			check(
				weapon.availableUsesToID == num(w[5]),
				`availableUsesToID {weapon.availableUsesToID}, the original {w[5]}`
			)
		end
	end),

	["Armor.proc returns the original's damage with no hero buff involved"] = world(function()
		local rows = fixture.A
		check(rows ~= nil and #rows == 8, "fixture A")
		for _, w in rows do
			local armor = Class.make(J.ClothArmor)
			local ok, r = pcall(function()
				return armor:proc(char(J.Char.Alignment.ENEMY), char(J.Char.Alignment[w[2]]), num(w[3]))
			end)
			check(ok, "Armor.proc failed: " .. tostring(r))
			check(r == num(w[4]), `proc({w[2]}, {w[3]}) gave {r}, the original {w[4]}`)
			check(armor.usesLeftToID == num(w[5]), `usesLeftToID {armor.usesLeftToID}, the original {w[5]}`)
			check(
				armor.availableUsesToID == num(w[6]),
				`availableUsesToID {armor.availableUsesToID}, the original {w[6]}`
			)
		end
	end),

	["Heap's effects and burn work with a scene up"] = world(function(Dungeon)
		local Heap = J.Heap
		-- with no scene the original's effects throw (GameScene.emitter() is null), and the port's
		local ok, err = pcall(Heap.burnFX, 20)
		check(not ok and noScene.isNpe(err), "burnFX needs a scene: " .. tostring(err))
		ok, err = pcall(Heap.evaporateFX, 20)
		check(not ok and noScene.isNpe(err), "evaporateFX needs a scene: " .. tostring(err))
		-- a GameScene made without create(), with its groups: the burns below run in view, where the
		-- effects take its emitters
		local down = noScene.bareScene(J)

		local makers: { [string]: () -> any } = {
			scroll = function()
				return Class.make(J.ScrollOfIdentify)
			end,
			dewdrop = function()
				return Class.make(J.Dewdrop)
			end,
			food = function()
				return Class.make(J.Food)
			end,
		}
		local rows = fixture.H
		check(rows ~= nil and #rows == 5, "fixture H")
		for _, w in rows do
			local level = Class.make(J.SewerLevel)
			level:setSize(8, 8)
			level.heaps = Class.make(J.SparseArray)
			level.heroFOV[20] = true
			Dungeon.level = level
			local h = Class.make(Heap)
			h.pos = 20
			level.heaps:put(h.pos, h)
			for name in string.gmatch(w[2], "[^+]+") do
				h:drop(makers[name]())
			end
			local burnt, e = pcall(function()
				h:burn()
			end)
			check(burnt, `burning {w[2]} in view failed: {e}`)
			local names = {}
			for _, item in h.items do
				table.insert(names, (string.gsub(Class.name(Class.of(item) :: any), "^" .. PKG, "")))
			end
			local items = if #names == 0 then "-" else table.concat(names, ",")
			check(h.items:size() == num(w[3]), `{w[2]}: {h.items:size()} items, the original {w[3]}`)
			check(items == w[4], `{w[2]}: {items}, the original {w[4]}`)
			local kept = tostring(level.heaps:get(h.pos) ~= nil)
			check(kept == w[5], `{w[2]}: heap kept {kept}, the original {w[5]}`)
		end

		-- remains and a skeleton rattle when opened
		for _, t in { Heap.Type.REMAINS, Heap.Type.SKELETON } do
			local h = Class.make(Heap)
			h.pos = 20
			h.type = t
			local linked, dropped = false, false
			h.sprite = {
				link = function()
					linked = true
				end,
				drop = function()
					dropped = true
				end,
			}
			local opened, oe = pcall(function()
				-- a hero with no buffs: RingOfWealth.tryForBonusDrop asks for its rings' buffs
				h:open({
					pos = 21,
					buff = function(): any
						return nil
					end,
					buffs = function(): any
						return Class.make(J.HashSet)
					end,
				})
			end)
			check(opened, `opening {t:name()} failed: {oe}`)
			check(h.type == Heap.Type.HEAP and linked and dropped, `{t:name()} opens into a heap`)
		end
		down()
	end),

	["Item.classFor gives the armor curse Corrosion, not the buff of that name"] = function()
		local Armor = J.Armor
		local Glyph = Armor.Glyph
		-- the buff Corrosion ported before the curse: J then finds it by its simple name
		local buff = { __name = "Corrosion", __fullName = PKG .. "actors.buffs.Corrosion" }
		local put = fake("Corrosion", buff)
		local saved = { Glyph.common, Glyph.uncommon, Glyph.rare, Glyph.curses }
		Glyph.common = nil
		local ok, err = pcall(function()
			check(J.has("Corrosion") and J.opt("Corrosion") == buff, "J finds the buff by its simple name")
			local curse = J.Item.classFor(PKG .. "items.armor.curses.Corrosion")
			check(curse ~= buff, "classFor gave the buff for the armor curse")
			check(Class.name(curse) == PKG .. "items.armor.curses.Corrosion", "classFor gave the curse's class")

			Glyph.tables()
			local rows = fixture.C
			check(rows ~= nil and #rows == 8 and Glyph.curses.length == 8, "the curse table's size")
			for _, w in rows do
				local c = Glyph.curses[num(w[2])]
				if J.isStandIn(c) then
					check(c ~= buff, `curses[{w[2]}] is the buff`)
				else
					check(Class.name(c) == PKG .. w[3], `curses[{w[2]}] is {Class.name(c)}, the original {w[3]}`)
				end
			end
			check(Glyph.curses[1] == curse, "curses[1] is items.armor.curses.Corrosion")
		end)
		Glyph.common, Glyph.uncommon, Glyph.rare, Glyph.curses = saved[1], saved[2], saved[3], saved[4]
		put()
		if not ok then
			error(err, 0)
		end
	end,
}
