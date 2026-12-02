-- The effects and particles (issue #89) against the original's own output: tests/fixtures/effects.txt,
-- printed by tools/oracle/EffectsOracle.java (the original compiled unchanged, run headless:
-- bash tools/oracle/run-effects.sh), is replayed on the port with the same calls, seeds and frame
-- times:
-- - every particle factory (the 24 particle classes, MagicMissile's particles, Splash's factory, the
--   spectral wall in each region) and all 37 Speck types poured from an Emitter under a seed: each
--   particle's place, life, size, scale, angle, motion and colour after every update, and the
--   generator's next int after the run (the draws were the same);
-- - MagicMissile's placement, speed and flight time between two points for every type, its flight
--   update by update and when it calls back; setSpeed;
-- - the four Beams' placement, angle and stretch, and their fade; Lightning.Arc's jittered halves
--   under a seed and Lightning's fade and callback; Chains' links, duration and callback;
-- - Flare's and CircleArc's triangle fans (vertices and indices) and their curves; Halo's texture
--   (a row and a column of alpha); TorchHalo and ShieldHalo over a sprite; the blocks' tints; the
--   Wound and Surprise fades; Identification's and Degradation's specks under a seed;
-- - Pushing as an actor: act's answer with and without a sprite in a group, its effect's motion and
--   the callback, and pushingExistsForChar;
-- - the frames of Effects and BannerSprites, ShadowBox's box, BadgeBanner's highlight points.
-- Values the port keeps in doubles where Java keeps floats (Visual's motion) are compared to a
-- relative 1e-3; draws, counts, flags and lives match exactly.
--
-- Not reached headless by the oracle, so not compared: what needs the scene, the tiles, PixelScene,
-- the interface or the sprites (CellEmitter, BlobEmitter, Ripple's and CheckedCell's and
-- TargetedCell's cell placement, EmoIcon, SpellSprite, Fireball, Enchanting, Transmuting,
-- FloatingText's texts and their stacking), and Speck BUBBLE's scale, which PixelScene aligns.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local f32 = J.Jm.f32
local make = Class.make

local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local fixture: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/effects.txt"), "[^\r\n]+") do
	local w = {}
	for x in string.gmatch(line, "%S+") do
		table.insert(w, x)
	end
	table.insert(fixture, w)
end

-- the fixture's lines whose tag is one of `tags` and, when given, whose second word is `name`
local function tagged(tags: { string }, name: string?): { { string } }
	local out = {}
	for _, w in fixture do
		if table.find(tags, w[1]) and (name == nil or w[2] == name) then
			table.insert(out, w)
		end
	end
	return out
end

local function same(w: string?, v: any): boolean
	if type(v) == "number" then
		local n = tonumber(w)
		if n == nil then
			return false
		end
		return n == v or math.abs(n - v) <= 1e-3 * math.max(1, math.abs(n))
	end
	return w == tostring(v)
end

-- the port's records against the fixture's lines, in order
local function compare(want: { { string } }, got: { { any } }, what: string, skip: { [number]: boolean }?)
	check(#want > 0, what .. ": no lines in the fixture")
	for i = 1, math.max(#want, #got) do
		local w, g = want[i], got[i]
		if w == nil or g == nil then
			error(`{what}: {#got} records, the fixture has {#want}`, 2)
		end
		if #w ~= #g then
			error(`{what}: line {i} has {#g} values, the fixture {#w}:\n  {table.concat(w, " ")}`, 2)
		end
		for k = 1, #w do
			if not (skip and skip[k]) and not same(w[k], g[k]) then
				error(
					`{what}: line {i} value {k} is {tostring(g[k])}, the original {w[k]}\n  {table.concat(w, " ")}`,
					2
				)
			end
		end
	end
end

-- a record: the values given, then the elements of any plain table among them, in order
local function rec(...: any): { any }
	local out = {}
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "table" and getmetatable(v) == nil then
			for _, x in v do
				table.insert(out, x)
			end
		else
			table.insert(out, v)
		end
	end
	return out
end

local function simple(o: any): string
	local n = Class.of(o).__fullName
	return string.match(n, "([^%.]+)$") or n
end

local function vis(v: any): { any }
	return {
		v.x,
		v.y,
		v.scale.x,
		v.scale.y,
		v.angle,
		v.speed.x,
		v.speed.y,
		v.acc.x,
		v.acc.y,
		v.angularSpeed,
		v.rm,
		v.gm,
		v.bm,
		v.am,
		v.ra,
		v.ga,
		v.ba,
		v.aa,
	}
end

local function member(g: any): { any }
	if g == nil then
		return { "null" }
	end
	local extra
	if Class.isA(g, J.PixelParticle) then
		extra = { g.left, g.lifespan, g._size }
	elseif Class.isA(g, J.Speck) then
		extra = { g.left, g.lifespan, "-" }
	else
		extra = { "-", "-", "-" }
	end
	return rec(simple(g), g.exists, g.alive, extra, vis(g))
end

local function image(i: any): { any }
	return rec(i._width, i._height, i.origin.x, i.origin.y, vis(i))
end

local function setup()
	local Dungeon = J.Dungeon
	Dungeon.level = make(J.SewerLevel)
	Dungeon.level:setSize(16, 16)
	Dungeon.depth = 1
	J.Game.elapsed = 0
	J.Game.timeTotal = 0
end

local STEP = f32(0.07)
local STEPS = 12

-- a factory poured from an emitter at (10, 20, 8, 6) every STEP / 2, three times, under a seed
local function run(name: string, seed: number, makeFactory: () -> any, skip: { [number]: boolean }?)
	local Random, Game = J.Random, J.Game
	local got = {}
	Random.pushGenerator(seed)
	local fac = makeFactory()
	local e = make(J.Emitter)
	e:pos(10, 20, 8, 6)
	e:start(fac, f32(STEP / 2), 3)
	table.insert(got, rec("F", name, fac:lightMode()))
	for step = 0, STEPS - 1 do
		Game.elapsed = STEP
		e:update()
		for i = 0, e.members:size() - 1 do
			table.insert(got, rec("P", name, step, i, member(e.members:get(i))))
		end
	end
	table.insert(got, rec("FE", name, Random.Int(1000)))
	Random.popGenerator()
	compare(tagged({ "F", "P", "FE" }, name), got, "factory " .. name, skip)
end

local tests = {}

-- runs first (names sort digits first): WindParticle's static initializer draws, under its seed
tests["1 every particle factory pours what the original's pours"] = function()
	setup()
	local Random = J.Random
	Random.pushGenerator(77)
	local _ = J.WindParticle.FACTORY
	compare(tagged({ "WI" }), { rec("WI", J.WindParticle._angle, Random.Int(1000)) }, "WindParticle's statics")
	Random.popGenerator()

	local MM = J.MagicMissile
	local function splash(color: number, dir: number, cone: number): any
		local f = make(J.Splash.SplashFactory)
		f.color, f.dir, f.cone = color, f32(dir), f32(cone)
		return f
	end
	local all = {
		{ "Blast", "BlastParticle", "FACTORY" },
		{ "Blood", "BloodParticle", "FACTORY" },
		{ "BloodBurst", "BloodParticle", "BURST" },
		{ "Challenge", "ChallengeParticle", "FACTORY" },
		{ "CorrosionMissile", "CorrosionParticle", "MISSILE" },
		{ "CorrosionSplash", "CorrosionParticle", "SPLASH" },
		{ "Earth", "EarthParticle", "FACTORY" },
		{ "EarthSmall", "EarthParticle", "SMALL" },
		{ "EarthFalling", "EarthParticle", "FALLING" },
		{ "Elmo", "ElmoParticle", "FACTORY" },
		{ "Energy", "EnergyParticle", "FACTORY" },
		{ "Flame", "FlameParticle", "FACTORY" },
		{ "Flow", "FlowParticle", "FACTORY" },
		{ "LeafGeneral", "LeafParticle", "GENERAL" },
		{ "LeafLevel", "LeafParticle", "LEVEL_SPECIFIC" },
		{ "Pitfall4", "PitfallParticle", "FACTORY4" },
		{ "Pitfall8", "PitfallParticle", "FACTORY8" },
		{ "PoisonMissile", "PoisonParticle", "MISSILE" },
		{ "PoisonSplash", "PoisonParticle", "SPLASH" },
		{ "PurpleMissile", "PurpleParticle", "MISSILE" },
		{ "PurpleBurst", "PurpleParticle", "BURST" },
		{ "RainbowBurst", "RainbowParticle", "BURST" },
		{ "Sacrificial", "SacrificialParticle", "FACTORY" },
		{ "ShadowMissile", "ShadowParticle", "MISSILE" },
		{ "ShadowCurse", "ShadowParticle", "CURSE" },
		{ "ShadowUp", "ShadowParticle", "UP" },
		{ "Shaft", "ShaftParticle", "FACTORY" },
		{ "Smoke", "SmokeParticle", "FACTORY" },
		{ "SmokeSpew", "SmokeParticle", "SPEW" },
		{ "Snow", "SnowParticle", "FACTORY" },
		{ "Spark", "SparkParticle", "FACTORY" },
		{ "SparkStatic", "SparkParticle", "STATIC" },
		{ "Web", "WebParticle", "FACTORY" },
		{ "Wind", "WindParticle", "FACTORY" },
		{ "Wool", "WoolParticle", "FACTORY" },
		{ "MMMagic", MM.MagicParticle, "FACTORY" },
		{ "MMMagicAttract", MM.MagicParticle, "ATTRACTING" },
		{ "MMEarth", MM.EarthParticle, "FACTORY" },
		{ "MMEarthBurst", MM.EarthParticle, "BURST" },
		{ "MMEarthAttract", MM.EarthParticle, "ATTRACT" },
		{ "MMShamanRed", MM.ShamanParticle, "RED" },
		{ "MMShamanBlue", MM.ShamanParticle, "BLUE" },
		{ "MMShamanPurple", MM.ShamanParticle, "PURPLE" },
		{ "MMShamanElmo", MM.ShamanParticle, "ELMO" },
		{ "MMWhite", MM.WhiteParticle, "FACTORY" },
		{ "MMWhiteYellow", MM.WhiteParticle, "YELLOW" },
		{ "MMWhiteWall", MM.WhiteParticle, "WALL" },
		{ "MMSlow", MM.SlowParticle, "FACTORY" },
		{ "MMForce", MM.ForceParticle, "FACTORY" },
		{ "MMWard", MM.WardParticle, "FACTORY" },
		{ "MMWardUp", MM.WardParticle, "UP" },
	}
	local seed = 1000
	for _, c in all do
		local cls = c[2]
		run(c[1], seed, function()
			return (if type(cls) == "string" then J[cls] else cls)[c[3]]
		end)
		seed += 1
	end
	run("Splash", seed, function()
		return splash(0xCC0000, -1.5707963, 3.1415926)
	end)
	run("SplashCone", seed + 1, function()
		return splash(0x5bc1e3, 0.25, 0.5)
	end)
	-- the spectral wall's bricks by region
	for _, depth in { 1, 7, 12, 17, 22 } do
		J.Dungeon.depth = depth
		run("SpectralWall" .. depth, 2000 + depth, function()
			return J.SpectralWallParticle.FACTORY
		end)
	end
	J.Dungeon.depth = 1
end

tests["every Speck type moves, turns and fades as the original's"] = function()
	setup()
	local Speck = J.Speck
	for _, t in
		{
			0,
			1,
			2,
			3,
			4,
			5,
			6,
			7,
			8,
			9,
			10,
			11,
			12,
			13,
			14,
			15,
			101,
			102,
			103,
			104,
			105,
			106,
			107,
			108,
			109,
			110,
			111,
			112,
			113,
			114,
			115,
			116,
			117,
			118,
			119,
			120,
			121,
		}
	do
		-- BUBBLE's scale is aligned by PixelScene, which is not ported (scale.x and scale.y)
		run("Speck" .. t, 3000 + t, function()
			return Speck.factory(t)
		end, if t == Speck.BUBBLE then { [13] = true, [14] = true } else nil)
	end
	local still = make(Speck):image(Speck.COIN)
	compare(tagged({ "SI" }), { rec("SI", member(still), still._width, still._height) }, "Speck.image")
end

local function emitter(e: any): { any }
	return {
		e.x,
		e.y,
		e.width,
		e.height,
		e.on,
		e.lightMode,
		e.interval,
		e.quantity,
		e.count,
		e.time,
		e.members:size(),
	}
end

tests["MagicMissile flies from point to point and calls back as the original's"] = function()
	setup()
	local Random, Game, PointF = J.Random, J.Game, J.PointF
	local got = {}
	for _, w in tagged({ "MM" }) do
		local type = tonumber(w[2]) :: number
		Random.pushGenerator(4000 + type)
		local m = make(J.MagicMissile)
		local landed = false
		m:reset(type, make(PointF, 12.5, 40.25), make(PointF, 80, -3.5), function()
			landed = true
		end)
		table.insert(got, rec("MM", type, emitter(m), m.sx, m.sy, m._time))
		local step = 0
		while step < 30 and m.exists do
			Game.elapsed = f32(0.017)
			m:update()
			table.insert(got, rec("MMU", type, step, emitter(m), m._time, landed))
			step += 1
		end
		table.insert(got, rec("MME", type, Random.Int(1000)))
		Random.popGenerator()
	end
	local m = make(J.MagicMissile)
	m:reset(J.MagicMissile.FIRE, make(PointF, 0, 0), make(PointF, 30, 40), nil)
	Game.elapsed = f32(0.1)
	m:update()
	m:setSpeed(50)
	table.insert(got, rec("MMS", m.x, m.y, m.sx, m.sy, m._time))
	compare(tagged({ "MM", "MMU", "MME", "MMS" }), got, "MagicMissile")
end

tests["the beams are placed, stretched and faded as the original's"] = function()
	setup()
	local PointF, Beam = J.PointF, J.Beam
	local ends = {
		{ make(PointF, 10, 20), make(PointF, 74.5, 52) },
		{ make(PointF, 100, 8), make(PointF, 3, 90.25) },
		{ make(PointF, 5, 5), make(PointF, 5, 61) },
	}
	local got = {}
	for k, e in ends do
		local g = make(J.Group)
		for _, cls in { Beam.DeathRay, Beam.LightRay, Beam.SunRay, Beam.HealthRay } do
			local b = make(cls, e[1], e[2])
			g:add(b)
			table.insert(got, rec("BM", k - 1, simple(b), b._width, b._height, b.origin.x, b.origin.y, vis(b)))
			local step = 0
			while step < 70 and b.exists do
				J.Game.elapsed = f32(0.017)
				b:update()
				table.insert(got, rec("BMU", k - 1, simple(b), step, b.exists, vis(b)))
				step += 1
			end
		end
	end
	compare(tagged({ "BM", "BMU" }), got, "Beam")
end

tests["lightning arcs jitter, fade and call back as the original's"] = function()
	setup()
	local Random, PointF, Lightning = J.Random, J.PointF, J.Lightning
	local got = {}
	Random.pushGenerator(5000)
	local a1 = make(Lightning.Arc, make(PointF, 10, 20), make(PointF, 60, 35.5))
	local a2 = make(Lightning.Arc, make(PointF, -4, 7), make(PointF, -40, 70))
	for _, a in { a1, a2 } do
		table.insert(got, rec("LA", image(a.arc1), image(a.arc2)))
	end
	local called = 0
	local l = make(Lightning, J.ArrayList.of(a1, a2), function()
		called += 1
	end)
	local step = 0
	while step < 25 and l.exists do
		J.Game.elapsed = f32(0.017)
		l:update()
		table.insert(got, rec("LU", step, l.exists, called, l.life, image(a1.arc1), image(a2.arc2)))
		step += 1
	end
	table.insert(got, rec("LE", Random.Int(1000)))
	Random.popGenerator()
	compare(tagged({ "LA", "LU", "LE" }), got, "Lightning")
end

tests["chains lay their links and call back as the original's"] = function()
	setup()
	local PointF = J.PointF
	local called = 0
	local c = make(J.Chains, make(PointF, 8, 8), make(PointF, 70, 31), J.Effects.Type.CHAIN, function()
		called += 1
	end)
	local got = { rec("CH", c.chains.length, c.duration, c.rotation, c.distance) }
	local step = 0
	while step < 30 and c.exists do
		J.Game.elapsed = f32(0.017)
		c:update()
		local links = {}
		for i = 0, c.chains.length - 1 do
			table.insert(links, c.chains[i].x)
			table.insert(links, c.chains[i].y)
		end
		table.insert(got, rec("CHU", step, c.exists, called, links))
		step += 1
	end
	compare(tagged({ "CH", "CHU" }), got, "Chains")
end

local function list(a: any, n: number): { any }
	local out = {}
	for i = 0, n - 1 do
		table.insert(out, a[i])
	end
	return out
end

tests["flares and arcs build the original's fans and curves"] = function()
	setup()
	local PointF = J.PointF
	local got = {}
	for _, sh in { { 6, 32 }, { 5, 24 }, { 8, 16 }, { 3, 64 } } do
		local n = sh[1]
		local fl = make(J.Flare, n, sh[2])
		table.insert(got, rec("FLV", n, sh[2], list(fl.vertices, (n * 2 + 1) * 4), "|", list(fl.indices, n * 3)))
	end
	local fl = make(J.Flare, 6, 32):color(0xFFFF00, true)
	local g = make(J.Group)
	fl:show(g, make(PointF, 40, 50), 2)
	table.insert(got, rec("FL", vis(fl)))
	local step = 0
	while step < 40 and fl.exists do
		J.Game.elapsed = f32(0.06)
		fl:update()
		table.insert(got, rec("FLU", step, fl.exists, vis(fl)))
		step += 1
	end
	for _, sweep in { 1, 0.75, 0.3, 0.05 } do
		local a = make(J.CircleArc, 12, 9.5)
		a:setSweep(f32(sweep))
		a:updateTriangles()
		table.insert(got, rec("CA", f32(sweep), list(a.verticesBuffer, (12 * 2 + 1) * 4), "|", list(a.indices, 12 * 3)))
	end
	local a = make(J.CircleArc, 6, 20)
	a:show(g, make(PointF, 3, 4), 0.5)
	step = 0
	while step < 12 and a.exists do
		J.Game.elapsed = f32(0.06)
		a:update()
		table.insert(got, rec("CAU", step, a.exists, a:getSweep(), vis(a)))
		step += 1
	end
	compare(tagged({ "FLV", "FL", "FLU", "CA", "CAU" }), got, "Flare and CircleArc")

	-- the fan drawn (FanTexture, the port's own): a ray at 15 degrees is lit, the gap at 45 and
	-- the corners are clear
	local fan = J.FanTexture.new(32)
	J.FanTexture.paint(fan, fl.vertices, fl.indices, 18, fl.texture)
	local px = fan.pixmap
	check(bit32.band(px:getPixel(83, 69), 0xFF) > 0, "the flare's first ray is drawn")
	check(px:getPixel(64 + 14, 64 + 14) == 0, "the gap between the rays is clear")
	check(px:getPixel(0, 0) == 0, "the flare's corner is clear")
end

-- the sprite the halos and blocks follow: a 12 x 15 visual at (30, 40)
local function target(): any
	return make(J.Visual, 30, 40, 12, 15)
end

tests["the halo texture and the halos follow the original's"] = function()
	setup()
	make(J.Halo)
	local pm = J.TextureCache.get(J.Halo)._bitmap
	local row, col = {}, {}
	for i = 0, pm:getWidth() - 1 do
		table.insert(row, bit32.band(pm:getPixel(i, 128), 0xFF))
		table.insert(col, bit32.band(pm:getPixel(40, i), 0xFF))
	end
	local got = {
		rec("HA", "row", row),
		rec("HA", "col", col),
		rec("HA", "rgb", string.format("%x", pm:getPixel(128, 128)), string.format("%x", pm:getPixel(3, 3))),
	}

	local s = target()
	local t = make(J.TorchHalo, s)
	local h = make(J.ShieldHalo, s)
	table.insert(got, rec("HU", "init", t._width, t._height, vis(t), vis(h)))
	for step = 0, 29 do
		J.Game.elapsed = f32(0.05)
		if step == 12 then
			t:putOut()
		end
		if step == 4 then
			h:putOut()
		end
		if t.exists then
			t:update()
		end
		if h.exists then
			h:update()
		end
		s.x = f32(s.x + f32(1.5))
		table.insert(got, rec("HU", step, t.exists, vis(t), h.exists, vis(h)))
	end
	compare(tagged({ "HA", "HU" }), got, "halos")
end

tests["the blocks tint their sprite as the original's"] = function()
	setup()
	local s = target()
	local got = {}
	local ice = J.IceBlock.freeze(s)
	for step = 0, 9 do
		J.Game.elapsed = f32(0.07)
		ice:update()
		table.insert(got, rec("BL", "ice", step, vis(s)))
	end
	s:resetColor()
	local dark = J.DarkBlock.darken(s)
	dark:update()
	table.insert(got, rec("BL", "dark", vis(s)))
	dark:lighten()
	table.insert(got, rec("BL", "light", vis(s), dark.exists))
	local glow = J.GlowBlock.lighten(s)
	for step = 0, 5 do
		J.Game.timeTotal = f32(f32(0.13) * step)
		glow:update()
		table.insert(got, rec("BL", "glow", step, vis(s)))
	end
	J.Game.timeTotal = 0
	glow:darken()
	table.insert(got, rec("BL", "dim", vis(s)))
	compare(tagged({ "BL" }), got, "blocks")
end

tests["wounds and surprises fade as the original's"] = function()
	setup()
	local v = make(J.Visual, 20, 30, 16, 15)
	local g = make(J.Group)
	local w = make(J.Wound)
	g:add(w)
	w:reset(v)
	w.angle = 30
	local s = make(J.Surprise)
	g:add(s)
	s:reset(v)
	local got = { rec("WU", "init", image(w), image(s)) }
	for step = 0, 19 do
		J.Game.elapsed = f32(0.06)
		if w.exists then
			w:update()
		end
		if s.exists then
			s:update()
		end
		table.insert(got, rec("WU", step, w.exists, vis(w), s.exists, vis(s)))
	end
	compare(tagged({ "WU" }), got, "Wound and Surprise")
end

tests["identification and degradation specks fly as the original's"] = function()
	setup()
	local Random, PointF, Degradation = J.Random, J.PointF, J.Degradation
	local got = {}
	Random.pushGenerator(6000)
	local groups = {
		{ "identify", make(J.Identification, make(PointF, 50, 60)) },
		{ "weapon", Degradation.weapon(make(PointF, 10, 20)) },
		{ "armor", Degradation.armor(make(PointF, -5, 7.5)) },
		{ "ring", Degradation.ring(make(PointF, 0, 0)) },
		{ "wand", Degradation.wand(make(PointF, 33, 3)) },
	}
	for _, e in groups do
		local g = e[2]
		local step = 0
		while step < 36 and g.exists do
			J.Game.elapsed = f32(0.06)
			g:update()
			local r = rec("ID", e[1], step, g.exists, g.members:size())
			for i = 0, g.members:size() - 1, 5 do
				table.insert(r, "|")
				for _, x in member(g.members:get(i)) do
					table.insert(r, x)
				end
			end
			table.insert(got, r)
			step += 1
		end
	end
	table.insert(got, rec("IDE", Random.Int(1000)))
	Random.popGenerator()
	compare(tagged({ "ID", "IDE" }), got, "Identification and Degradation")
end

-- the oracle's PushSprite: a sprite whose cells map to fixed points
local function pushSprite(): any
	local s = make(J.Visual)
	s.worldToCamera = function(_self: any, cell: number): any
		return make(J.PointF, f32(cell * f32(3.5)), f32(f32(cell * f32(1.25)) - 4))
	end
	return s
end

tests["Pushing holds the actors and moves its sprite as the original's"] = function()
	setup()
	local Actor, Pushing = J.Actor, J.Pushing
	Actor.clear()
	local parent = make(J.Group)
	local r1, r2, r3 = make(J.Rat), make(J.Rat), make(J.Rat)
	r1.sprite = pushSprite()
	r2.sprite = pushSprite()
	parent:add(r1.sprite)
	parent:add(r2.sprite)
	r1.sprite.visible = false
	J.Dungeon.level.heroFOV[37] = true
	local called = { 0, 0, 0 }
	local p1 = make(Pushing, r1, 20, 37, function()
		called[1] += 1
	end)
	local p2 = make(Pushing, r2, 50, 51, function()
		called[2] += 1
	end)
	local p3 = make(Pushing, r3, 5, 6, function()
		called[3] += 1
	end)
	Actor.add(p1)
	Actor.add(p2)
	Actor.add(p3)
	local got = {
		rec("PU", "prio", p1:actPriority(), Pushing.pushingExistsForChar(r1), Pushing.pushingExistsForChar(r3)),
	}
	local a3 = p3:act()
	local a1 = p1:act()
	local a2 = p2:act()
	table.insert(
		got,
		rec("PU", "act", a3, a1, a2, r1.sprite.visible, r2.sprite.visible, parent.members:size(), Actor.all():size())
	)
	for step = 0, 13 do
		J.Game.elapsed = f32(0.017)
		parent:update()
		table.insert(
			got,
			rec(
				"PU",
				step,
				r1.sprite.x,
				r1.sprite.y,
				r2.sprite.x,
				r2.sprite.y,
				called[1],
				called[2],
				called[3],
				Pushing.pushingExistsForChar(r1)
			)
		)
	end
	Actor.clear()
	compare(tagged({ "PU" }), got, "Pushing")
end

tests["the effects' frames, the shadow box and the badge highlights are the original's"] = function()
	setup()
	local function frame(i: any): { any }
		local r = i:frame()
		return { r.left, r.top, r.right, r.bottom, i._width, i._height }
	end
	local got = {}
	local Effects, BannerSprites = J.Effects, J.BannerSprites
	for _, t in Effects.Type.values() do
		table.insert(got, rec("EF", t:name(), frame(Effects.get(t))))
	end
	for _, t in BannerSprites.Type.values() do
		table.insert(got, rec("BS", t:name(), frame(BannerSprites.get(t))))
	end
	local box = make(J.ShadowBox)
	box:boxRect(10, 20, 100, 50)
	table.insert(
		got,
		rec("SB", box.x, box.y, box._width, box._height, box.scale.x, box.scale.y, box:width(), box:height())
	)
	local tx = J.TextureCache.get(J.Assets.Interfaces.BADGES)
	local n = (tx.width // 16) * (tx.height // 16)
	local g = make(J.Group)
	for i = 0, n - 1 do
		local img = J.BadgeBanner.image(i)
		img.x = 7
		img.y = 9
		g:add(img)
		J.BadgeBanner.highlight(img, i)
		local star = g.members:get(g.members:size() - 1)
		table.insert(got, rec("BH", i, star.x, star.y))
	end
	compare(tagged({ "EF", "BS", "SB", "BH" }), got, "frames")
end

tests["every effect class loads, and the ones that need a scene wait for it"] = function()
	setup()
	for _, n in
		{
			"BadgeBanner",
			"BannerSprites",
			"Beam",
			"BlobEmitter",
			"CellEmitter",
			"Chains",
			"CheckedCell",
			"CircleArc",
			"DarkBlock",
			"Degradation",
			"Effects",
			"EmoIcon",
			"Enchanting",
			"Fireball",
			"Flare",
			"FloatingText",
			"GlowBlock",
			"IceBlock",
			"Identification",
			"Lightning",
			"MagicMissile",
			"Pushing",
			"Ripple",
			"ShadowBox",
			"ShieldHalo",
			"Speck",
			"SpellSprite",
			"Splash",
			"Surprise",
			"Swap",
			"TargetedCell",
			"TorchHalo",
			"Transmuting",
			"Wound",
		}
	do
		check(J[n] ~= nil, n)
	end
	-- with no scene up, GameScene hands out no emitter and no spell sprite: CellEmitter and
	-- SpellSprite throw there, as the original's do (a NullPointerException)
	local ok, err = pcall(J.CellEmitter.center, 5)
	check(not ok and string.find(tostring(err), "attempt to index nil", 1, true) ~= nil, "CellEmitter needs a scene")
	local ch = { sprite = { visible = true } }
	ok, err = pcall(J.SpellSprite.show, ch, J.SpellSprite.FOOD)
	check(not ok and string.find(tostring(err), "attempt to index nil", 1, true) ~= nil, "SpellSprite needs a scene")
	-- FloatingText's icon film is text_icons.png in 7 x 8 cells
	local FloatingText = J.FloatingText
	local r = FloatingText.iconFilm:get(FloatingText.HEALING)
	check(r ~= nil and math.abs(r:width() * 128 - 7) < 1e-4, "FloatingText's icon film")
	-- a targeted cell is saved and restored as the original's
	local cell = make(J.TargetedCell)
	cell.pos, cell.time = 37, 3
	local b = make(J.Bundle)
	cell:storeInBundle(b)
	local back = make(J.TargetedCell)
	back:restoreFromBundle(b)
	check(back.pos == 37 and back.time == 3, "TargetedCell's bundle")
end

-- WandOfLightning.fx (WandOfLightning.java:167, 175-196): an arc from the caster's sprite to the
-- target's and one from the target to each char it chains to, sprite centre to sprite centre, all
-- made before the callback, each Arc's constructor drawing its two Random.Float(-4, 4) from the
-- game's generator; one Lightning holding them goes in front of the caster's sprite. The wands
-- oracle replaces Lightning with a double that draws nothing, so this is the port against the
-- original's code: the callback (onZap's damage rolls) must see the generator four draws on.
tests["WandOfLightning's arcs go sprite to sprite and draw before the callback"] = function()
	setup()
	local Actor, Random = J.Actor, J.Random
	Actor.clear()
	J.PathFinder.setMapSize(16, 16)
	local parent = make(J.Group)
	local function placed(ch: any, pos: number, x: number, y: number): any
		ch.pos = pos
		ch.sprite = make(J.Visual, x, y, 16, 16)
		parent:add(ch.sprite)
		Actor.add(ch)
		return ch
	end
	local user = placed(make(J.Rat), 100, 3, 5)
	user.alignment = J.Char.Alignment.ALLY
	local hit = placed(make(J.Rat), 37, 40, 50)
	local chained = placed(make(J.Rat), 38, 70, 50)
	local before = J.Item.curUser
	J.Item.curUser = user

	local wand = make(J.WandOfLightning)
	-- fx reads only where the bolt stopped
	local bolt = { collisionPos = 37 }
	local seed = 4242
	Random.pushGenerator(seed)
	local atCallback = nil
	wand:fx(bolt, function()
		atCallback = Random.Int(1000000)
	end)
	Random.popGenerator()
	J.Item.curUser = before
	Actor.clear()

	Random.pushGenerator(seed)
	for _ = 1, 4 do
		Random.Float(-4, 4)
	end
	local want = Random.Int(1000000)
	Random.popGenerator()
	check(atCallback == want, `the callback saw the generator at {atCallback}, four arc draws give {want}`)

	check(
		wand.affected:size() == 2 and wand.affected:get(0) == hit and wand.affected:get(1) == chained,
		"the target and the char next to it are affected"
	)
	check(wand.arcs:size() == 2, `two arcs, not {wand.arcs:size()}`)
	local function at(p: any, x: number, y: number): boolean
		return p.x == x and p.y == y
	end
	local a1, a2 = wand.arcs:get(0), wand.arcs:get(1)
	check(at(a1.start, 11, 13) and at(a1["end"], 48, 58), "the first arc runs caster to target")
	check(at(a2.start, 48, 58) and at(a2["end"], 78, 58), "the second arc runs target to its neighbour")
	local front = parent.members:get(parent.members:size() - 1)
	check(Class.isA(front, J.Lightning) and front.arcs == wand.arcs, "one Lightning with the arcs, in front")
end

-- BlobEmitter's bound is a field initialiser, so it exists before the constructor body calls the
-- blob's use(): VaultFlameTraps.use (VaultFlameTraps.java:174-177) narrows it to 0.4..0.6 and pours
-- ElmoParticle every 0.3; a plain blob keeps the whole cell (BlobEmitter.java:42). Making the emitter
-- needs no scene, but emit() reads the level and the hero's sight, so the oracle does not run it.
tests["a blob's use() sets up its emitter's bound as the original's"] = function()
	setup()
	local traps = make(J.VaultFlameTraps)
	local em = make(J.BlobEmitter, traps)
	check(traps.emitter == em, "use() keeps the emitter")
	local b = em.bound
	check(
		b.left == f32(0.4) and b.top == f32(0.4) and b.right == f32(0.6) and b.bottom == f32(0.6),
		`VaultFlameTraps' bound is {b.left} {b.top} {b.right} {b.bottom}`
	)
	check(em.factory == J.ElmoParticle.FACTORY, "VaultFlameTraps pours ElmoParticle")
	check(em.on and em.interval == f32(0.3) and em.quantity == 0, "poured every 0.3")

	local plain = make(J.BlobEmitter, make(J.Blob))
	local p = plain.bound
	check(p.left == 0 and p.top == 0 and p.right == 1 and p.bottom == 1, "a plain blob's bound")
end

return tests
