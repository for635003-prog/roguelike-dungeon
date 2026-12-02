-- Keys, bags and journal pages give the original's results: every K*, B* and D* line of
-- tests/fixtures/armor.txt, printed by tools/oracle/ArmorOracle.java from the original compiled
-- headless (bash tools/oracle/run-armor.sh), is rebuilt here from the same calls on the port:
-- each key's depth, fields, text, save and its round trip, stacking by depth, and pick up (the
-- journal's key count and the items discovered); each bag's fields, text, save, what it can hold
-- empty and full, what it grabs from a backpack of eight items, its holster flag, iteration and
-- detaching; the guide, alchemy and region lore pages' document, page, text and save, their pick
-- up (the page found) and Guidebook's pick up with its messages.
--
-- The world is tests/lib/armor_world.luau's. WornKey's support prompt is off on both sides
-- (SPDSettings.supportNagged(true)): the prompt saves the game and opens a window.
local A = require("../lib/armor_world")
local J, Class = A.J, A.Class
local line, esc, cname = A.line, A.esc, A.cname
local want, expect, canonLines, world = A.want, A.expect, A.canonLines, A.world

local tests = {}

local function key(cl: any, depth: number): any
	return Class.make(cl, depth)
end

local KEYS = { "IronKey", "GoldenKey", "CrystalKey", "WornKey" }

tests["keys: depth, text, save, stacking and pick up"] = A.env(function()
	local got = {}
	world()
	J.SPDSettings.supportNagged(true)
	for _, n in KEYS do
		local cl = J[n]
		local c = cname(cl)
		table.insert(got, line("KD", c, Class.make(cl).depth))
		for _, depth in { 0, 3 } do
			local k = key(cl, depth)
			table.insert(
				got,
				line(
					"K",
					c,
					depth,
					k:image(),
					k.depth,
					k.stackable,
					k.unique,
					k:isUpgradable(),
					k:isIdentified(),
					k:value(),
					esc(k:name()),
					esc(k:title()),
					esc(k:info())
				)
			)
			table.insert(got, line("KB", c, depth, A.bundleOf(k)))
			local back = J.Bundle.read(A.bundleOf(k)):get("item")
			table.insert(got, line("KR", c, depth, cname(Class.of(back)), back.depth))
		end
		table.insert(
			got,
			line(
				"KS",
				c,
				key(cl, 3):isSimilar(key(cl, 3)),
				key(cl, 3):isSimilar(key(cl, 4)),
				key(cl, 3):isSimilar(key(J.GoldenKey, 3))
			)
		)
	end
	for _, n in KEYS do
		local cl = J[n]
		world()
		local k = key(cl, 2)
		k:quantity(2)
		local r = k:doPickUp(A.hero, A.hero.pos)
		local Notes = J.Notes
		table.insert(
			got,
			line(
				"KP",
				cname(cl),
				r,
				Notes.keyCount(key(cl, 2)),
				Notes.keyCount(key(cl, 1)),
				J.Statistics.itemTypesDiscovered:contains(cl)
			)
		)
		A.log("KP " .. cname(cl), got)
	end
	local tags = { "KD", "K", "KB", "KR", "KS", "KP" }
	expect(canonLines(want(tags, { "KP" })), canonLines(got), "keys")
end)

local BAGS = { "Bag", "VelvetPouch", "PotionBandolier", "ScrollHolder", "MagicalHolster" }
local KINDS = { "potion", "scroll", "seed", "stone", "water", "knife", "armor", "key", "pouch" }

local function kind(k: string): any
	if k == "potion" then
		return Class.make(J.PotionOfHealing)
	elseif k == "scroll" then
		return Class.make(J.ScrollOfIdentify)
	elseif k == "seed" then
		return Class.make(J.Sungrass.Seed)
	elseif k == "stone" then
		return Class.make(J.StoneOfAugmentation)
	elseif k == "water" then
		return Class.make(J.Waterskin)
	elseif k == "knife" then
		-- the oracle's fixed set id (the original draws one from SecureRandom)
		local w = Class.make(J.ThrowingKnife)
		w.setID = J.MissileWeapon.setIdOf(J.Long.fromNumber(77777777777))
		return w
	elseif k == "armor" then
		return Class.make(J.LeatherArmor)
	elseif k == "key" then
		return Class.make(J.IronKey, 1)
	end
	return Class.make(J.VelvetPouch)
end

local function names(items: any): string
	local n = {}
	for _, i in items do
		table.insert(n, cname(Class.of(i)) .. "x" .. A.str(i:quantity()))
	end
	return if #n == 0 then "-" else table.concat(n, ",")
end

tests["bags: capacity, what each can hold, and what it grabs"] = A.env(function()
	local got = {}
	for _, n in BAGS do
		local cl = J[n]
		local c = cname(cl)
		world()
		local b = Class.make(cl)
		table.insert(
			got,
			line(
				"B",
				c,
				b:image(),
				b:capacity(),
				b:value(),
				esc(b:name()),
				esc(b:info()),
				b.unique,
				b:defaultAction(),
				b:isUpgradable(),
				b:isIdentified(),
				A.bundleOf(b)
			)
		)
		for _, k in KINDS do
			table.insert(got, line("BH", c, k, b:canHold(kind(k))))
		end

		local full = Class.make(cl)
		for _ = 1, full:capacity() do
			full.items:add(Class.make(J.LeatherArmor))
		end
		table.insert(
			got,
			line(
				"BF",
				c,
				full:canHold(Class.make(J.LeatherArmor)),
				full:canHold(Class.make(J.VelvetPouch)),
				full:canHold(full.items:get(0))
			)
		)
		full.items:set(0, Class.make(J.PotionOfHealing))
		full.items:set(1, Class.make(J.Sungrass.Seed))
		full.items:set(2, Class.make(J.ThrowingKnife))
		table.insert(
			got,
			line(
				"BF2",
				c,
				full:canHold(Class.make(J.PotionOfHealing)),
				full:canHold(Class.make(J.Sungrass.Seed)),
				full:canHold(Class.make(J.ThrowingKnife)),
				full:canHold(Class.make(J.ScrollOfIdentify))
			)
		)

		world()
		local pack = Class.make(J.Bag)
		pack.owner = A.hero
		local knife = nil
		for _, k in { "potion", "scroll", "seed", "stone", "water", "knife", "armor", "potion" } do
			local it = kind(k)
			if Class.isA(it, J.ThrowingKnife) then
				knife = it
			end
			it:collect(pack)
		end
		table.insert(got, line("BP", c, names(pack.items)))
		local bag = Class.make(cl)
		local ok = bag:collect(pack)
		table.insert(got, line("BG", c, ok, names(pack.items), names(bag.items), knife.holster, bag.owner == A.hero))
		table.insert(got, line("BIT", c, names(pack), pack:contains(knife), pack:contains(Class.make(J.LeatherArmor))))
		table.insert(got, line("BGB", c, A.bundleOf(bag)))
		bag:detach(pack)
		table.insert(got, line("BD", c, names(pack.items), knife.holster, bag.owner == nil))
		A.log("B " .. c, got)
	end
	local tags = { "B", "BH", "BF", "BF2", "BP", "BG", "BIT", "BGB", "BD" }
	expect(canonLines(want(tags, { "B" })), canonLines(got), "bags")
end)

local function pageLines(got: { string }, tag: string, p: any)
	table.insert(
		got,
		line(
			tag,
			cname(Class.of(p)),
			p:image(),
			esc(p:page()),
			p:document():name(),
			esc(p:name()),
			esc(p:title()),
			esc(p:desc()),
			p:isUpgradable(),
			p:isIdentified(),
			p.stackable,
			p.unique,
			A.bundleOf(p)
		)
	)
end

local function firstPage(doc: any): string
	for _, page in doc:pageNames() do
		return page
	end
	error("no pages")
end

tests["journal pages: document, page, text, save and pick up"] = A.env(function()
	local Document = J.Document
	local got = {}
	world()
	local gp = Class.make(J.GuidePage)
	gp:page(Document.GUIDE_EXAMINING)
	pageLines(got, "D", gp)
	local ap = Class.make(J.AlchemyPage)
	ap:page("Stones")
	pageLines(got, "D", ap)
	for _, doc in Document.values() do
		local p = J.RegionLorePage.pageForDoc(doc)
		p:page(firstPage(p:document()))
		pageLines(got, "DR " .. doc:name(), p)
		local back = J.Bundle.read(A.bundleOf(p)):get("item")
		table.insert(got, line("DRR", doc:name(), cname(Class.of(back)), esc(back:page())))
	end
	for _, which in { "guide", "alchemy", "lore" } do
		world()
		local p
		if which == "guide" then
			p = Class.make(J.GuidePage)
			p:page(Document.GUIDE_SURPRISE_ATKS)
		elseif which == "alchemy" then
			p = Class.make(J.AlchemyPage)
			p:page("Potions")
		else
			p = Class.make(J.RegionLorePage.Sewers)
			p:page(firstPage(p:document()))
		end
		local r = p:doPickUp(A.hero, A.hero.pos)
		table.insert(got, line("DP", which, r, p:document():isPageFound(p:page()), p:document():isPageRead(p:page())))
		A.log("DP " .. which, got)
	end
	world()
	-- the mobile interface: the headless original has no screen for the full one
	J.SPDSettings.interfaceSize(0)
	local g = Class.make(J.Guidebook)
	table.insert(
		got,
		line("DG", g:image(), esc(g:name()), esc(g:desc()), g:isUpgradable(), g:isIdentified(), A.bundleOf(g))
	)
	local r = g:doPickUp(A.hero, A.hero.pos)
	local found = {}
	for _, page in Document.ADVENTURERS_GUIDE:pageNames() do
		table.insert(found, page .. "=" .. tostring(Document.ADVENTURERS_GUIDE:isPageFound(page)))
	end
	table.insert(got, line("DGP", r, table.concat(found, ",")))
	A.log("DG", got)
	local tags = { "D", "DR", "DRR", "DP", "DG", "DGP" }
	expect(canonLines(want(tags, { "DP", "DG" })), canonLines(got), "journal")
end)

-- this game's own name (docs/PORTING.md section 9): picking up the worn key never saves for or
-- shows the support window, where the original's first pick up does both
tests["this game's own name: the worn key shows no support window"] = A.env(function()
	local Dungeon, Game, SPDSettings = J.Dungeon, J.Game, J.SPDSettings
	local saveAll, runOnRenderThread = Dungeon.saveAll, Game.runOnRenderThread
	local calls = {}
	Dungeon.saveAll = function()
		table.insert(calls, "save")
	end
	Game.runOnRenderThread = function(_fn: any)
		table.insert(calls, "window")
	end
	local ok, err = pcall(function()
		for _, on in { false, true } do
			J.Rebrand.ON = on
			world()
			SPDSettings.supportNagged(false)
			table.clear(calls)
			local r = Class.make(J.WornKey, 2):doPickUp(A.hero, A.hero.pos)
			local expected = if on then "" else "save window"
			if r ~= true or table.concat(calls, " ") ~= expected then
				error(`Rebrand.ON {on}: picked up {r}, did "{table.concat(calls, " ")}", want "{expected}"`)
			end
		end
	end)
	Dungeon.saveAll, Game.runOnRenderThread = saveAll, runOnRenderThread
	J.Rebrand.ON = true
	if not ok then
		error(err, 0)
	end
end)

tests.__cleanup = A.cleanup

return tests
