-- The glyphs and curses give the original's results: every G*, S*, V* line of
-- tests/fixtures/armor.txt, printed by tools/oracle/ArmorOracle.java from the original compiled
-- headless (bash tools/oracle/run-armor.sh), is rebuilt here from the same calls on the port:
-- names and descriptions; AntiMagic.RESISTS (sorted: Java's HashSet of classes iterates in
-- identity-hash order); every glyph's and curse's proc on Leather armor +0 and +3 under 40 seeds,
-- with both characters' HP, places and buffs, the toxic gas and plants it left, and the next draw;
-- the hero-only glyphs (Potential, Metabolism) with the hero as defender; AntiMagic.drRoll,
-- Obfuscation.stealthBoost, Swiftness, Flow and Bulk speed boosts and Camouflage.activate;
-- Viscosity's deferral at +0 to +4 and the deferred damage acting; Stone's damage for six
-- accuracy and evasion pairs with Bless, Hex and Daze. Buff saves are compared without their
-- actor ids.
--
-- What neither side reaches headless (see the oracle's header): CellEmitter needs a scene, so the
-- original throws a NullPointerException right after Entanglement's and Overgrowth's effects (the
-- oracle prints EX where the port, whose CellEmitter is the view, returns the damage: the spec
-- reads a fired Entanglement or Overgrowth as EX and checks everything else; AntiEntropy's
-- Freezing reaches CellEmitter only on cells the hero sees, so its cases see none; Displacement's
-- teleport needs the camera, so its defender is immovable and the teleport refuses it); Repulsion's push (an
-- actor that only acts with sprites; WandOfBlastWave is not ported here either); Multiplicity's
-- MirrorImage (the hero branch: MirrorImage is not ported yet) and the spawned mob's appearance
-- (ScrollOfTeleportation.appear needs its sprite: the spawn cases read that throw as EX, after the
-- mob is on the level); Potential's wand charging (no wands held on either side). Multiplicity's
-- spawn itself, by duplication and from the level's rotation, is compared in its own test.
local A = require("../lib/armor_world")
local J, Class = A.J, A.Class
local line, fb, esc, cname = A.line, A.fb, A.esc, A.cname
local want, expect, canonLines, world = A.want, A.expect, A.canonLines, A.world

local tests = {}

local GLYPHS: { any } = {}
for _, l in want({ "GN" }) do
	table.insert(GLYPHS, Class.byName(A.PKG .. A.words(l)[2]))
end

tests["names, descriptions and AntiMagic.RESISTS"] = A.env(function()
	local got = {}
	for _, cl in GLYPHS do
		local g = Class.make(cl)
		table.insert(got, line("GN", cname(cl), esc(g:name()), esc(g:name("Foo")), esc(g:desc()), g:curse()))
	end
	local names = {}
	for _, c in J.AntiMagic.RESISTS do
		local n = if rawget(c, "__unported") then c.__name else string.match(Class.name(c), "([^%.]+)$")
		table.insert(names, n)
	end
	-- Java sorts Strings by UTF-16 code units: these are ASCII, as Lua's byte order
	table.sort(names)
	table.insert(got, line("GR", #names, table.concat(names, ",")))
	expect(want({ "GN", "GR" }), got, "names")
end)

local function charLines(got: { string }, tag: string, who: string, ch: any)
	for _, b in ch:buffs() do
		table.insert(got, line(tag .. "B", who, cname(Class.of(b)), A.bundleOf(b)))
	end
end

tests["every glyph's proc under 40 seeds at +0 and +3"] = A.env(function()
	local Random = J.Random
	local Alignment = J.Char.Alignment
	local W = A.W
	local got = {}
	for _, cl in GLYPHS do
		for _, lvl in { 0, 3 } do
			for seed = 1, 40 do
				world()
				local att, def
				if cl == J.Multiplicity then
					-- boxed in by walls and chars, so no mob is spawned
					def = A.tchar(Alignment.ALLY, 1 + W)
					att = A.tchar(Alignment.ENEMY, 2 + W)
					A.tchar(Alignment.ENEMY, 1 + 2 * W)
					A.tchar(Alignment.ENEMY, 2 + 2 * W)
				else
					att = A.tchar(Alignment.ENEMY, A.A_POS)
					def = A.tchar(Alignment.ALLY, A.D_POS)
				end
				if cl == J.Displacement then
					-- an immovable defender: the teleport (ScrollOfTeleportation's) refuses it
					def._properties:add(J.Char.Property.IMMOVABLE)
				end
				if cl == J.AntiEntropy then
					-- unseen cells: Freezing.affect then reaches no CellEmitter
					for i = 0, A.level:length() - 1 do
						A.level.heroFOV[i] = false
					end
				end
				local a = Class.make(J.LeatherArmor)
				a:level(lvl)
				local g = Class.make(cl)
				Random.pushGenerator(seed)
				local ok, r: any = pcall(g.proc, g, a, att, def, 10)
				local nxt = Random.Int(1000)
				Random.popGenerator()
				-- the original throws once CellEmitter is reached (no scene), after the effect: the
				-- port too, and the line says EX as the oracle's
				if not ok and string.find(tostring(r), "attempt to index nil", 1, true) ~= nil then
					r = "EX"
				elseif not ok then
					error(cname(cl) .. " " .. lvl .. " " .. seed .. ": " .. tostring(r), 0)
				end
				local tag = cname(cl) .. " " .. lvl .. " " .. seed
				table.insert(got, line("GP", tag, r, att.HP, att.pos, def.HP, def.pos, nxt))
				charLines(got, "GP", tag .. " a", att)
				charLines(got, "GP", tag .. " d", def)
				local gas = A.level.blobs:get(J.ToxicGas)
				if gas ~= nil then
					table.insert(got, line("GPG", tag, gas.volume, gas.cur[def.pos]))
				end
				for _, p in A.level.plants:valueList() do
					table.insert(got, line("GPP", tag, cname(Class.of(p)), p.pos))
				end
				A.log("GP " .. tag, got)
			end
		end
	end
	expect(canonLines(want({ "GP", "GPB", "GPG", "GPP" }, { "GP" }), "id"), canonLines(got, "id"), "procs")
end)

-- Multiplicity's spawn: two free cells beside the defender (a TChar, so never the hero's
-- MirrorImage). Against a Rat it duplicates the Rat; against a TChar (not a Mob) the level makes a
-- mob from its rotation. The mob goes on the level, then ScrollOfTeleportation.appear meets its
-- missing sprite: the original throws a NullPointerException there (EX), the port an error on
-- the nil sprite, which the spec reads as EX.
tests["Multiplicity spawns a mob beside the defender under 200 seeds"] = A.env(function()
	local Random = J.Random
	local Alignment = J.Char.Alignment
	local W = A.W
	local got = {}
	for _, kind in { "rat", "tchar" } do
		for seed = 1, 200 do
			world()
			local def = A.tchar(Alignment.ALLY, 1 + W)
			local att
			if kind == "rat" then
				att = Class.make(J.Rat)
				att.pos = 2 + W
				att.HP = 3
				att.sprite = A.fakeSprite()
				J.Actor.add(att)
			else
				att = A.tchar(Alignment.ENEMY, 2 + W)
			end
			local a = Class.make(J.LeatherArmor)
			local g = Class.make(J.Multiplicity)
			Random.pushGenerator(seed)
			local ok, r: any = pcall(g.proc, g, a, att, def, 10)
			local nxt = Random.Int(1000)
			Random.popGenerator()
			local tag = kind .. " " .. seed
			if not ok then
				if not string.find(tostring(r), "interruptMotion", 1, true) then
					error(tag .. ": " .. tostring(r), 0)
				end
				r = "EX"
			end
			table.insert(got, line("GM", tag, r, att.HP, def.HP, A.level.mobs:size(), nxt))
			for _, m in A.level.mobs:toArray() do
				local st = cname(Class.of(m.state))
				table.insert(got, line("GMM", tag, cname(Class.of(m)), m.pos, m.HP, m.HT, m.alignment, st))
				charLines(got, "GM", tag .. " m", m)
			end
		end
	end
	expect(canonLines(want({ "GM", "GMM", "GMB" }), "id"), canonLines(got, "id"), "multiplicity")
end)

tests["the hero-only glyphs with the hero as defender"] = A.env(function()
	local Random = J.Random
	local got = {}
	for _, n in { "Potential", "Metabolism", "Thorns", "Affection" } do
		local cl = J[n]
		for seed = 1, 30 do
			world()
			local hero = A.hero
			hero.HP = 5
			local att = A.tchar(J.Char.Alignment.ENEMY, A.HERO_POS - 1)
			local a = Class.make(J.LeatherArmor)
			local g = Class.make(cl)
			Random.pushGenerator(seed)
			local r = g:proc(a, att, hero, 10)
			local nxt = Random.Int(1000)
			Random.popGenerator()
			local tag = cname(cl) .. " " .. seed
			table.insert(got, line("GH", tag, r, att.HP, hero.HP, nxt))
			charLines(got, "GH", tag .. " a", att)
			charLines(got, "GH", tag .. " h", hero)
			A.log("GH " .. tag, got)
		end
	end
	expect(canonLines(want({ "GH", "GHB" }, { "GH" }), "id"), canonLines(got, "id"), "hero procs")
end)

tests["the glyphs' static helpers"] = A.env(function()
	local Random = J.Random
	local Alignment = J.Char.Alignment
	local Terrain = J.Terrain
	local got = {}
	world()
	local t = A.tchar(Alignment.ALLY, A.A_POS)
	for lvl = -1, 5 do
		for seed = 1, 3 do
			Random.pushGenerator(seed)
			local v = J.AntiMagic.drRoll(t, lvl)
			local nxt = Random.Int(1000)
			Random.popGenerator()
			table.insert(got, line("SD", lvl, seed, v, nxt))
		end
		table.insert(got, line("SO", lvl, fb(J.Obfuscation.stealthBoost(t, lvl))))
	end
	for _, place in { "alone", "near", "far" } do
		for _, vis in { false, true } do
			for _, lvl in { -1, 0, 3, 7 } do
				world()
				local o = A.tchar(Alignment.ALLY, A.A_POS)
				o.sprite.visible = vis
				if place == "near" then
					A.tchar(Alignment.ENEMY, A.A_POS + 2)
				elseif place == "far" then
					A.tchar(Alignment.ENEMY, 12 + 12 * A.W)
				end
				Random.pushGenerator(lvl + 10)
				local v = J.Swiftness.speedBoost(o, lvl)
				local nxt = Random.Int(1000)
				Random.popGenerator()
				table.insert(got, line("SS", place, vis, lvl, fb(v), nxt))
			end
		end
	end
	local Flow = J.Flow
	for _, vis in { false, true } do
		for _, lvl in { -1, 0, 1, 4 } do
			world()
			local o = A.tchar(Alignment.ALLY, A.A_POS)
			o.sprite.visible = vis
			J.Level.set(A.A_POS, Terrain.WATER)
			Random.pushGenerator(lvl + 20)
			local wet = Flow.speedBoost(o, lvl)
			o.pos = A.A_POS + A.W
			local ft = o:buff(Flow.FlowTracker)
			local tracked = Flow.speedBoost(o, lvl)
			if ft ~= nil then
				ft:detach()
			end
			local dry = Flow.speedBoost(o, lvl)
			local nxt = Random.Int(1000)
			Random.popGenerator()
			local saved = if ft == nil then "-" else A.bundleOf(ft)
			table.insert(got, line("SF", vis, lvl, fb(wet), fb(tracked), fb(dry), saved, nxt))
		end
	end
	for _, terrain in { Terrain.EMPTY, Terrain.DOOR, Terrain.OPEN_DOOR } do
		for _, lvl in { -1, 0, 2 } do
			world()
			local o = A.tchar(Alignment.ALLY, A.A_POS)
			J.Level.set(A.A_POS, terrain)
			table.insert(got, line("SB", terrain, lvl, fb(J.Bulk.speedBoost(o, lvl))))
		end
	end
	for _, lvl in { -1, 0, 1, 4 } do
		world()
		local o = A.tchar(Alignment.ALLY, A.A_POS)
		J.Camouflage.activate(o, lvl)
		local inv = o:buff(J.Invisibility)
		table.insert(got, line("SC", lvl, if inv == nil then "-" else A.bundleOf(inv)))
	end
	local tags = { "SD", "SO", "SS", "SF", "SB", "SC" }
	expect(canonLines(want(tags), "id"), canonLines(got, "id"), "statics")
end)

tests["Viscosity: deferring damage, and the deferred damage acting"] = A.env(function()
	local Viscosity = J.Viscosity
	local got = {}
	for lvl = 0, 4 do
		for _, dmg in { 0, 1, 3, 10, 17 } do
			world()
			local t = A.tchar(J.Char.Alignment.ALLY, A.A_POS)
			local vt = J.Buff.affect(t, Viscosity.ViscosityTracker)
			vt.level = lvl
			local r = vt:deferDamage(dmg)
			local dd = t:buff(Viscosity.DeferedDamage)
			table.insert(got, line("VD", lvl, dmg, r, if dd == nil then "-" else A.bundleOf(dd)))
			A.log("VD " .. lvl .. " " .. dmg, got)
		end
	end
	world()
	local t = A.tchar(J.Char.Alignment.ALLY, A.A_POS)
	local dd = J.Buff.affect(t, Viscosity.DeferedDamage)
	dd:extend(25)
	dd:extend(J.Jm.f32(3.5))
	table.insert(
		got,
		line("VX", esc(dd:desc()), dd:iconTextDisplay(), dd:icon(), dd:totalIncomingDMG(), A.bundleOf(dd))
	)
	for i = 0, 5 do
		dd:act()
		table.insert(got, line("VA", i, t.HP, dd.damage, t:buff(Viscosity.DeferedDamage) ~= nil))
	end
	A.log("VA", got)
	local tags = { "VD", "VX", "VA" }
	expect(canonLines(want(tags, { "VD", "VA" }), "id"), canonLines(got, "id"), "viscosity")
end)

tests["Stone: the hit chance turned into damage"] = A.env(function()
	local got = {}
	local skills = { { 10, 10 }, { 20, 5 }, { 5, 20 }, { 0, 0 }, { 12, 0 }, { -3, 4 } }
	for _, s in skills do
		for _, dmg in { 1, 7, 10, 33 } do
			for _, variant in { "none", "bless", "hex", "daze" } do
				world()
				local a = A.tchar(J.Char.Alignment.ENEMY, A.A_POS)
				local d = A.tchar(J.Char.Alignment.ALLY, A.D_POS)
				a.acc = s[1]
				d.def = s[2]
				if variant == "bless" then
					J.Buff.affect(a, J.Bless, 5)
				elseif variant == "hex" then
					J.Buff.affect(d, J.Hex, 5)
				elseif variant == "daze" then
					J.Buff.affect(a, J.Daze, 5)
					J.Buff.affect(d, J.Bless, 5)
				end
				local r = Class.make(J.Stone):proc(Class.make(J.LeatherArmor), a, d, dmg)
				table.insert(got, line("SN", s[1], s[2], dmg, variant, r, J.Stone.testingEvasion()))
			end
		end
	end
	expect(want({ "SN" }), got, "Stone")
end)

tests.__cleanup = A.cleanup

return tests
