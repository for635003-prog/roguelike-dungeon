-- The sprites package (issue #91) against the original: every line of tests/fixtures/sprites.txt,
-- printed by tools/oracle/SpritesOracle.java from the original's sprite classes run headless
-- (bash tools/oracle/run-sprites.sh), is rebuilt here from the port with the same calls, frame
-- time and seeds, and must read the same:
-- - every sprite as constructed and each of its animations (fps, looped, frame rects), StatueSprite
--   and MirrorSprite armour tiers, HeroSprite's tiers, avatars and sprint;
-- - scripted sequences frame by frame with the callbacks into the char or the caller in the order
--   and on the frame they fire: place, move, attack with and without a callback, flash, jump, a
--   paused attack completing at once (PARALYSED), interrupted motion, die and its fade, fall, and
--   the hero's operate, zap, read, move, fly and jump;
-- - the State visuals: which effect each state adds and removes, paused, and the alpha of an
--   invisible sprite fading in, flashing and coming back. The effects themselves (emitters, halos,
--   blocks, flares) are the effects package's, J.view stand-ins here; the oracle runs them on a
--   GameScene made without create() and a generator of their own, so only which fields hold one is
--   compared. Emotes (EmoIcon) are not compared: while EmoIcon is not ported, hideSleep cannot see
--   an emote is a Sleep one;
-- - every ItemSpriteSheet and Icons constant with its frame, an ItemSprite of each image, pick(),
--   Glowing and a glowing sprite, heaps dropped on water, floor, grass and high grass and from
--   another cell (with the landing sound's random pitch), a DiscardedItemSprite;
-- - MissileSprite's angle, spin, flip, velocity and flight time for fifteen thrown weapons in six
--   directions, a crossbow's darts, and resets from and to sprites, with the frame each lands;
-- - the subclasses' own overrides stepped frame by frame, with their callbacks into the char:
--   GnollTricksterSprite's dart thrown from range and its attack next to the target, GooSprite's
--   pump up, pumped attack (the warning kept until it lands, then idle and onAttackComplete) and a
--   plain attack dropping the warning, SentrySprite's hover and its zap (onZapComplete), ImpSprite's
--   death, MimicSprite.Ebony's alpha and MobSprite.update's sleeping rule.
-- RatKingSprite's frames depend on the holiday: the oracle pins Holiday to NONE, as the spec
-- runner pins the day to one with no holiday (tests/run.luau).
-- "R" lines are the generator's next number after a part: the draws were the same. Lines the
-- oracle marks "~" hold positions the port's Visual.updateMotion integrates in doubles where Java
-- uses floats (drops, falls, a discarded item): those compare within 1e-3.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32
local make = Class.make

local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local fixture: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/sprites.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

-- ---------------- printing as the oracle prints ----------------

local function f(v: number): string
	return Jm.fstr(f32(v))
end

local function b(v: any): string
	return tostring(v == true)
end

local function rect(r: any): string
	if r == nil then
		return "null"
	end
	return f(r.left) .. "," .. f(r.top) .. "," .. f(r.right) .. "," .. f(r.bottom)
end

-- the original's field names of the animations, and the port's (docs/PORTING.md section 9)
local FIELD = {
	idle = "_idle",
	attack = "_attack",
	operate = "_operate",
	zap = "_zap",
	die = "_die",
	pumpAttack = "_pumpAttack",
	read = "_read",
}
local function fieldOf(name: string): string
	return FIELD[name] or name
end

local ANIMS = { "idle", "run", "attack", "operate", "zap", "die" }

local function anim(a: any): string
	if a == nil then
		return "null"
	end
	local parts = { f(a.delay) .. " " .. b(a.looped) }
	for i = 0, a._frames.length - 1 do
		table.insert(parts, rect(a._frames[i]))
	end
	return table.concat(parts, " ")
end

local function animName(s: any, ...: string): string
	local cur = s.curAnim
	if cur == nil then
		return "null"
	end
	local names = table.clone(ANIMS)
	for _, n in { ... } do
		table.insert(names, n)
	end
	for _, n in names do
		if s[fieldOf(n)] == cur then
			return n
		end
	end
	return "other"
end

local function color(v: any): string
	return table.concat({ f(v.rm), f(v.gm), f(v.bm), f(v.am), f(v.ra), f(v.ga), f(v.ba), f(v.aa) }, " ")
end

local got: { string } = {}
local function p(s: string)
	table.insert(got, s)
end

local function sprite(name: string, s: any, ...: string)
	p(
		`S {name} tex {s._texture.width}x{s._texture.height} raise {f(s.perspectiveRaise)} shadow {b(s.renderShadow)} {f(
			s.shadowWidth
		)} {f(s.shadowHeight)} {f(s.shadowOffset)} blood {Jm.i32(s:blood())} size {f(s._width)} {f(s._height)} frame {rect(
			s:frame()
		)} cur {s.curFrame} {animName(s, ...)} color {color(s)} flip {b(s.flipHorizontal)} ooffov {b(
			s.visibleOutOfFFOV
		)}`
	)
	local names = table.clone(ANIMS)
	for _, n in { ... } do
		table.insert(names, n)
	end
	for _, n in names do
		p(`A {name} {n} {anim(s[fieldOf(n)])}`)
	end
end

-- ---------------- the world the oracle sets up ----------------

local E = f32(1 / 60)
local frame = 0

local function step(g: any, elapsed: number?)
	local e = elapsed or E
	J.Game.elapsed = e
	J.Game.timeTotal = f32(J.Game.timeTotal + e)
	frame += 1
	g:update()
end

local function ev(label: string, what: string)
	p(`E {label} {frame} {what}`)
end

local function bline(label: string, s: any)
	p(
		`B {label} {frame} {f(s.x)} {f(s.y)} {b(s.flipHorizontal)} {animName(s, "fly", "read")} {s.curFrame} {b(
			s.finished
		)} {b(s.paused)} {b(s.isMoving)} {f(s.am)} {f(s.ra)} {f(s.ga)} {f(s.ba)} {f(s.shadowOffset)} {b(s.exists)}`
	)
end

local function frames(label: string, g: any, s: any, n: number)
	for _ = 1, n do
		step(g)
		bline(label, s)
	end
end

-- the chars the sequences link, recording the sprite's callbacks into them
local function recRat(pos: number): any
	local rat = make(J.Rat)
	rat.state = rat.WANDERING
	rat.pos = pos
	rat.onAttackComplete = function()
		ev("char", "attackComplete")
	end
	rat.onOperateComplete = function()
		ev("char", "operateComplete")
	end
	rat.onMotionComplete = function()
		ev("char", "motionComplete")
	end
	return rat
end

local function cb(what: string): () -> ()
	return function()
		ev("callback", what)
	end
end

local level: any
local hero: any

-- ---------------- A: the sprites as constructed ----------------

local function sprites()
	local opt = J.opt
	sprite("RatSprite", make(J.RatSprite))
	sprite("AlbinoSprite", make(J.AlbinoSprite))
	sprite("SnakeSprite", make(J.SnakeSprite))
	sprite("GnollSprite", make(J.GnollSprite))
	sprite("GnollExileSprite", make(J.GnollExileSprite))
	sprite("GnollTricksterSprite", make(J.GnollTricksterSprite), "cast")
	sprite("SwarmSprite", make(J.SwarmSprite))
	sprite("CrabSprite", make(J.CrabSprite))
	sprite("HermitCrabSprite", make(J.HermitCrabSprite))
	sprite("GreatCrabSprite", make(J.GreatCrabSprite))
	sprite("SlimeSprite", make(J.SlimeSprite))
	sprite("CausticSlimeSprite", make(J.CausticSlimeSprite))
	sprite("WraithSprite", make(J.WraithSprite))
	sprite("BeeSprite", make(J.BeeSprite))
	sprite("SheepSprite", make(J.SheepSprite))
	sprite("StatueSprite", make(J.StatueSprite))
	sprite("PiranhaSprite", make(J.PiranhaSprite))
	sprite("PhantomPiranhaSprite", make(J.PhantomPiranhaSprite))
	sprite("GooSprite", make(J.GooSprite), "pump", "pumpAttack")
	for _, n in { "MimicSprite", "MimicSprite$Golden", "MimicSprite$Crystal", "MimicSprite$Ebony" } do
		sprite(n, make(opt(n)), "hiding", "advancedHiding")
	end
	sprite("RatKingSprite", make(J.RatKingSprite))
	sprite("MirrorSprite", make(J.MirrorSprite))
	sprite("GhostSprite", make(J.GhostSprite))
	sprite("ShopkeeperSprite", make(J.ShopkeeperSprite))
	sprite("ImpSprite", make(J.ImpSprite))
	sprite("ThiefSprite", make(J.ThiefSprite))
	sprite("BanditSprite", make(J.BanditSprite))
	sprite("FetidRatSprite", make(J.FetidRatSprite))
	for _, n in { "SentrySprite$Red", "SentrySprite$VaultScan", "SentrySprite$VaultLaser" } do
		sprite(n, make(opt(n)), "charging")
	end
	sprite("GuardianTrap$GuardianSprite", make(J.GuardianTrap.GuardianSprite))

	local statue = make(J.StatueSprite)
	for t = -1, 6 do
		statue:setArmor(t)
		p(`T statue {t} {anim(statue._idle)} | {anim(statue.run)} | {anim(statue._attack)} | {rect(statue:frame())}`)
	end
	local mirror = make(J.MirrorSprite)
	for t = 0, 6 do
		mirror:updateArmor(t)
		p(`T mirror {t} {anim(mirror._idle)} | {anim(mirror.run)} | {anim(mirror._die)} | {anim(mirror._attack)}`)
	end
	local HeroSprite = J.HeroSprite
	for t = 0, 6 do
		p(`T tiers {t} {rect(HeroSprite.tiers():get(t))} {rect(HeroSprite.avatar(J.HeroClass.WARRIOR, t):frame())}`)
	end

	local hs = make(HeroSprite)
	sprite("HeroSprite", hs, "fly", "read")
	hs:sprint(f32(1.5))
	p(`T sprint {f(hs.run.delay)}`)
end

-- ---------------- B: scripted sequences ----------------

local function sequences()
	local g = make(J.Group)
	local State = J.CharSprite.State

	local rat = recRat(25)
	local s = make(J.RatSprite)
	g:add(s)
	s:link(rat)
	bline("link", s)

	rat.pos = 26
	s:move(25, 26)
	bline("move", s)
	frames("move", g, s, 8)

	s:attack(24)
	frames("attack", g, s, 22)

	s:attack(27, cb("attack"))
	frames("attackCb", g, s, 22)

	s:flash()
	bline("flash", s)
	frames("flash", g, s, 5)

	s:jump(26, 28, cb("jump"))
	bline("jump", s)
	frames("jump", g, s, 14)
	rat.pos = 28

	s:jump(28, 26, 5, f32(0.2), cb("jump5"))
	frames("jump5", g, s, 14)
	rat.pos = 26

	s:attack(25)
	step(g)
	bline("paused", s)
	s:add(State.PARALYSED)
	bline("paused", s)
	frames("paused", g, s, 3)
	s:remove(State.PARALYSED)
	frames("paused", g, s, 2)

	s:interruptMotion()
	s:move(26, 27)
	rat.pos = 27
	frames("interrupt", g, s, 2)
	s:interruptMotion()
	frames("interrupt", g, s, 2)
	p(`B dest {f(s:destinationCenter().x)} {f(s:destinationCenter().y)}`)

	s:idle()
	frames("idle", g, s, 3)

	s:die()
	bline("die", s)
	local i = 0
	while i < 200 and s.exists do
		step(g)
		bline("die", s)
		i += 1
	end
	s:play(s._idle)
	bline("dead", s)

	-- a mob falling into a chasm
	local rat2 = recRat(50)
	local s2 = make(J.RatSprite)
	g:add(s2)
	s2:link(rat2)
	s2:fall()
	i = 0
	while i < 70 and s2.exists do
		step(g)
		p(
			`~B fall {frame} {f(s2.x)} {f(s2.y)} {f(s2.scale.x)} {f(s2.scale.y)} {f(s2.am)} {f(s2.angularSpeed)} {f(
				s2.angle
			)} {f(s2.origin.x)} {f(s2.origin.y)} {b(s2.exists)}`
		)
		i += 1
	end

	-- the hero's sprite: operate, zap, read, move, fly, jump
	hero.pos = 40
	local h = make(J.HeroSprite)
	g:add(h)
	bline("hero", h)
	h:operate(41)
	frames("operate", g, h, 32)
	h:zap(39)
	frames("zap", g, h, 18)
	h:zap(41, cb("zap"))
	frames("zapCb", g, h, 18)
	h:read()
	frames("read", g, h, 32)
	hero.pos = 41
	h:move(40, 41)
	frames("heroMove", g, h, 8)
	hero.flying = true
	h:idle()
	bline("fly", h)
	hero.flying = false
	h:jump(41, 43, cb("heroJump"))
	bline("heroJump", h)
	frames("heroJump", g, h, 14)
	hero.pos = 43
	h:idle()
	frames("heroIdle", g, h, 2)
end

-- ---------------- C: the State visuals ----------------

local EFFECTS = {
	"burning",
	"levitation",
	"invisible",
	"iceBlock",
	"light",
	"chilled",
	"darkBlock",
	"marked",
	"healing",
	"shield",
	"hearts",
	"glowBlock",
	"_aura",
}

local function effects(s: any): string
	local out = {}
	for _, n in EFFECTS do
		table.insert(out, if s[n] ~= nil then "1" else "0")
	end
	return table.concat(out)
end

local function cline(label: string, s: any)
	p(`C {label} {frame} {effects(s)} {b(s.paused)} {f(s.am)} {f(s.aa)} {f(s.ra)} {f(s.ga)} {f(s.ba)}`)
end

local function states()
	local Random = J.Random
	local State = J.CharSprite.State
	Random.pushGenerator(99)
	local g = make(J.Group)
	local s = make(J.RatSprite)
	g:add(s)
	s:link(recRat(50))
	cline("link", s)

	for _, st in
		{
			State.BURNING,
			State.LEVITATING,
			State.FROZEN,
			State.ILLUMINATED,
			State.CHILLED,
			State.DARKENED,
			State.MARKED,
			State.HEALING,
			State.SHIELDED,
			State.HEARTS,
			State.GLOWING,
		}
	do
		s:add(st)
		cline("add " .. st:name(), s)
		step(g)
		p(`C added {st:name()} {effects(s)}`)
		s:remove(st)
		step(g)
		p(`C removed {st:name()} {effects(s)}`)
	end
	s:aura(0xFF00FF, 5)
	step(g)
	p(`C aura {effects(s)}`)
	s:clearAura()
	step(g)
	p(`C clearAura {effects(s)}`)

	s:add(State.PARALYSED)
	cline("paralysed", s)
	step(g)
	cline("paralysed", s)
	s:remove(State.PARALYSED)
	cline("unparalysed", s)

	-- an add and a remove in the same frame: the remove wins
	s:add(State.BURNING)
	s:remove(State.BURNING)
	step(g)
	p(`C addRemove {effects(s)}`)

	-- invisibility on a sprite of its own: the original's effects above leave holes in their group,
	-- which a new tweener fills (and so updates a frame later); the port's stand-ins leave none
	g = make(J.Group)
	s = make(J.RatSprite)
	g:add(s)
	s:link(recRat(51))
	s:add(State.INVISIBLE)
	for _ = 1, 28 do
		step(g)
		cline("invisible", s)
	end
	s:flash()
	for _ = 1, 5 do
		step(g)
		cline("invisibleFlash", s)
	end
	s:remove(State.INVISIBLE)
	step(g)
	cline("visible", s)

	s:add(State.BURNING)
	s:add(State.HEALING)
	s:add(State.INVISIBLE)
	step(g)
	cline("before kill", s)
	s:kill()
	cline("kill", s)

	Random.popGenerator()
end

-- ---------------- D: ItemSpriteSheet, ItemSprite, Glowing, drops ----------------

-- a class's constants (names in capitals holding numbers), sorted as Java's TreeMap sorts them
local function constants(cls: any): { string }
	local names = {}
	for k, v in cls do
		if type(k) == "string" and string.find(k, "^[A-Z][A-Z0-9_]*$") and type(v) == "number" then
			table.insert(names, k)
		end
	end
	table.sort(names)
	return names
end

local function dline(label: string, s: any)
	p(
		`~D {label} {frame} {f(s.x)} {f(s.y)} {f(s.speed.x)} {f(s.speed.y)} {f(s.acc.y)} {f(s.shadowOffset)} {f(
			s.dropInterval
		)} {b(s.visible)} {f(s.am)} {f(s.scale.x)} {b(s.exists)}`
	)
end

local function items()
	local ItemSpriteSheet = J.ItemSpriteSheet
	local ItemSprite = J.ItemSprite
	local Random = J.Random
	local images = {}
	local seen = {}
	for _, name in constants(ItemSpriteSheet) do
		local v = ItemSpriteSheet[name]
		local r = if name == "SIZE"
			then "-"
			else rect(ItemSpriteSheet.film:get(v)) .. " " .. f(ItemSpriteSheet.film:height(v))
		p(`I {name} {v} {r}`)
		if name ~= "SIZE" and not seen[v] then
			seen[v] = true
			table.insert(images, v)
		end
	end
	local Icons = ItemSpriteSheet.Icons
	for _, name in constants(Icons) do
		local v = Icons[name]
		p(`IC {name} {v} {if name == "SIZE" then "-" else rect(Icons.film:get(v))}`)
	end
	table.sort(images)
	for _, v in images do
		local s = make(ItemSprite, v)
		p(`IS {v} {f(s._width)} {f(s._height)} {f(s.perspectiveRaise)} {rect(s:frame())}`)
	end
	p(
		`IP {Jm.i32(ItemSprite.pick(ItemSpriteSheet.DART, 7, 7))} {Jm.i32(ItemSprite.pick(ItemSpriteSheet.GOLD, 3, 5))} {Jm.i32(
			ItemSprite.pick(0, 0, 0)
		)}`
	)

	local Glowing = ItemSprite.Glowing
	for i, gl in { make(Glowing, 0xFF0000), make(Glowing, 0x123456, f32(0.5)), make(Glowing, 0x80FF8000, f32(2.5)) } do
		p(`G {i - 1} {Jm.i32(gl.color)} {f(gl.red)} {f(gl.green)} {f(gl.blue)} {f(gl.period)}`)
	end

	local g = make(J.Group)
	local glowing = make(ItemSprite, ItemSpriteSheet.RING_GARNET, make(Glowing, 0x123456, f32(0.5)))
	g:add(glowing)
	for _ = 1, 70 do
		step(g)
		p(`G glow {frame} {color(glowing)}`)
	end
	glowing:glow(nil)
	p(`G none {color(glowing)}`)

	-- a heap dropped on water, on floor, on grass and high grass, and from another cell
	for _, cell in { 30, 31, 32, 33, 34 } do
		local heap = make(J.Heap)
		heap.pos = cell
		heap.seen = true
		heap:drop(make(J.Dart))
		local s = make(ItemSprite)
		g:add(s)
		heap.sprite = s
		s:link(heap)
		dline("link " .. cell, s)
		if cell == 34 then
			s:drop(cell - level:width() - 1)
		else
			s:drop()
		end
		dline("drop " .. cell, s)
		for _ = 1, 28 do
			step(g)
			dline("drop " .. cell, s)
		end
		p(`R drop {cell} {Random.Int(1000)}`)
	end

	local heap = make(J.Heap)
	heap.pos = 35
	heap.seen = true
	heap:drop(make(J.Dart))
	local ds = make(J.DiscardedItemSprite)
	g:add(ds)
	ds:link(heap)
	ds:drop()
	dline("discard", ds)
	local i = 0
	while i < 70 and ds.parent ~= nil do
		step(g)
		dline("discard", ds)
		i += 1
	end
	p(`D discarded {b(ds.parent == nil)}`)
end

-- ---------------- E: MissileSprite ----------------

local function tweenerOf(g: any, visual: any): any
	local found = nil
	for i = 1, g.length do
		local o = g.members._a[i]
		if o ~= nil and Class.isA(o, J.PosTweener) and o.visual == visual and o.alive then
			found = o
		end
	end
	return found
end

local function missile(g: any, name: string, item: any, from: any, to: any)
	local m = g:recycle(J.MissileSprite)
	local landed = false
	m:reset(from, to, item, function()
		landed = true
		ev("missile", name)
	end)
	local t = tweenerOf(g, m)
	p(
		`M {name} {f(m.angle)} {f(m.angularSpeed)} {b(m.flipHorizontal)} {f(m.speed.x)} {f(m.speed.y)} {f(t.interval)} {f(
			m.x
		)} {f(m.y)} {f(t.end_.x)} {f(t.end_.y)} {f(m.origin.x)} {f(m.origin.y)} {f(m._width)} {f(m._height)}`
	)
	local n = 0
	while not landed and n < 120 do
		step(g)
		n += 1
	end
	p(`M {name} landed {n} {b(m.exists)}`)
end

local function missiles()
	local g = make(J.Group)
	local names = {
		"Dart",
		"ParalyticDart",
		"ThrowingKnife",
		"ThrowingSpike",
		"FishingSpear",
		"ThrowingSpear",
		"Kunai",
		"Javelin",
		"Trident",
		"HeavyBoomerang",
		"Bolas",
		"Shuriken",
		"ThrowingStone",
		"ThrowingClub",
		"Tomahawk",
	}
	local pairs_ = { { 25, 29 }, { 29, 25 }, { 25, 85 }, { 85, 25 }, { 26, 63 }, { 63, 26 } }
	for _, name in names do
		local it = make(J[name])
		for _, pr in pairs_ do
			missile(g, `{name} {pr[1]}-{pr[2]}`, it, pr[1], pr[2])
		end
	end
	hero.belongings._weapon = make(J.Crossbow)
	missile(g, "Dart crossbow", make(J.Dart), 25, 29)
	missile(g, "ThrowingKnife crossbow", make(J.ThrowingKnife), 25, 29)
	hero.belongings._weapon = nil

	hero.pos = 40
	local h = make(J.HeroSprite)
	g:add(h)
	local rs = make(J.RatSprite)
	g:add(rs)
	rs:link(recRat(70))
	missile(g, "visual-cell", make(J.Shuriken), h, 70)
	missile(g, "cell-visual", make(J.Javelin), 40, rs)
	missile(g, "visual-visual", make(J.Bolas), h, rs)
end

-- ---------------- F: the subclasses' own overrides and their callbacks into the turn loop ----------------

local EXTRA = { "cast", "pump", "pumpAttack", "charging", "hiding", "advancedHiding" }

local function fl(label: string, s: any)
	p(
		`F {label} {frame} {f(s.x)} {f(s.y)} {b(s.flipHorizontal)} {animName(s, table.unpack(EXTRA))} {s.curFrame} {b(
			s.finished
		)} {b(s.paused)} {b(s.isMoving)} {f(s.am)} {f(s.ra)} {f(s.shadowOffset)} {b(s.exists)} {b(s.sleeping)} {b(
			s.visibleOutOfFFOV
		)}`
	)
end

local function ff(label: string, g: any, s: any, n: number)
	for _ = 1, n do
		step(g)
		fl(label, s)
	end
end

local function goo(label: string, s: any)
	p(`FG {label} {frame} {animName(s, table.unpack(EXTRA))} {s.pumpUpEmitterDist} {s.pumpUpEmitters:size()}`)
end

-- the oracle runs this part with the GameScene of states() up, where the sprites' emitters come
-- from; here they are the view's stand-ins. The emote a sleeping mob shows draws from the
-- generator in the original and is not ported, so no "R" line follows this part.
local function overrides()
	local g = make(J.Group)

	-- GnollTricksterSprite: a dart thrown from range lands and completes the attack; next to its
	-- target it attacks as any mob
	local tr = recRat(25)
	local ts = make(J.GnollTricksterSprite)
	g:add(ts)
	ts:link(tr)
	ts:attack(29)
	fl("trickster", ts)
	ff("trickster", g, ts, 24)
	ts:attack(26)
	ff("tricksterNear", g, ts, 18)

	-- GooSprite: pump up, the pumped attack keeps the warning until it lands, then the emitters
	-- fire, it idles and completes the attack; a plain attack drops the warning at once. The warning
	-- cells are the ones Goo sees: its field of view needs the level's blobs, which create() would
	-- make, sight blocked at the edges and the floor within passable, as a level's walls and floor are
	level.blobs = make(J.HashMap)
	for i = 0, level:length() - 1 do
		local x, y = i % level:width(), i // level:width()
		if x == 0 or y == 0 or x == level:width() - 1 or y == level:height() - 1 then
			level.losBlocking[i] = true
		else
			level.passable[i] = true
		end
	end
	local gr = recRat(64)
	local gs = make(J.GooSprite)
	g:add(gs)
	gs:link(gr)
	goo("link", gs)
	gs:pumpUp(1)
	goo("pumpUp", gs)
	step(g)
	goo("pumpUp", gs)
	gs:pumpAttack()
	goo("pumpAttack", gs)
	for _ = 1, 22 do
		step(g)
		goo("pumpAttack", gs)
	end
	gs:pumpUp(2)
	goo("pumpUp2", gs)
	gs:attack(65)
	goo("attack", gs)
	for _ = 1, 18 do
		step(g)
		goo("attack", gs)
	end
	gs:pumpUp(1)
	gr.pos = 65
	step(g)
	goo("moved", gs)
	gs:idle()
	goo("idle", gs)

	-- SentrySprite: it hovers with the time, not while paused; charging, then a zap completes at once
	local sentry = make(J.SentryRoom.Sentry)
	sentry.pos = 60
	sentry.onZapComplete = function()
		ev("sentry", "zapComplete")
	end
	local ss = make(J.SentrySprite.Red)
	g:add(ss)
	ss:link(sentry)
	fl("sentry", ss)
	ff("sentry", g, ss, 4)
	local State = J.CharSprite.State
	ss:add(State.PARALYSED)
	ff("sentryPaused", g, ss, 2)
	ss:remove(State.PARALYSED)
	ff("sentry", g, ss, 2)
	ss:charge()
	fl("charge", ss)
	ff("charge", g, ss, 2)
	ss:zap(64)
	fl("zap", ss)
	ff("zap", g, ss, 3)

	-- ImpSprite: its death bursts wool and erases it at once, with no fade
	local is = make(J.ImpSprite)
	g:add(is)
	is:link(recRat(66))
	is:die()
	fl("imp", is)
	ff("imp", g, is, 10)
	p(`F impErased {b(is.parent == nil)}`)

	-- MimicSprite.Ebony: hidden it is faint, a colour reset keeps it faint, any other animation
	-- restores its alpha
	local es = make(J.MimicSprite.Ebony)
	g:add(es)
	es:hideMimic(make(J.EbonyMimic))
	fl("ebonyHidden", es)
	es:resetColor()
	fl("ebonyReset", es)
	es:play(es.hiding)
	fl("ebonyHiding", es)
	es:alpha(f32(0.2))
	es:play(es._idle)
	fl("ebonyIdle", es)
	es:hideMimic(make(J.EbonyMimic))
	es:play(es.run)
	fl("ebonyRun", es)

	-- MobSprite.update: a living sleeping mob's sprite sleeps, an awake or dead one does not
	local sr = recRat(70)
	local rs = make(J.RatSprite)
	g:add(rs)
	rs:link(sr)
	ff("awake", g, rs, 1)
	sr.state = sr.SLEEPING
	ff("asleep", g, rs, 2)
	sr.HP = 0
	ff("asleepDead", g, rs, 1)
	sr.HP = sr.HT
	ff("asleepAlive", g, rs, 1)
	sr.state = sr.HUNTING
	ff("hunting", g, rs, 1)
end

-- ---------------- running the parts ----------------

local saved = {}

local function run()
	local Dungeon, Game, Camera = J.Dungeon, J.Game, J.Camera
	saved = {
		level = Dungeon.level,
		hero = Dungeon.hero,
		depth = Dungeon.depth,
		camera = Camera.main,
		instance = Game.instance,
		elapsed = Game.elapsed,
		timeTotal = Game.timeTotal,
	}
	-- a game with no scene up, as the oracle's
	Game.instance = {}
	Camera.main = make(Camera, 0, 0, 480, 320, 2)

	local Terrain = J.Terrain
	level = make(J.SewerLevel)
	level:setSize(12, 10)
	for i = 0, level:length() - 1 do
		level.map[i] = Terrain.EMPTY
	end
	level.water[26] = true
	level.water[30] = true
	level.map[31] = Terrain.EMPTY_SP
	level.map[32] = Terrain.GRASS
	level.map[33] = Terrain.HIGH_GRASS
	Dungeon.level = level
	Dungeon.depth = 1

	hero = make(J.Hero)
	hero.pos = 40
	hero.onAttackComplete = function()
		ev("hero", "attackComplete")
	end
	hero.onOperateComplete = function()
		ev("hero", "operateComplete")
	end
	hero.onMotionComplete = function()
		ev("hero", "motionComplete")
	end
	Dungeon.hero = hero

	local Random = J.Random
	Random.pushGenerator(1234)
	sprites()
	p(`R sprites {Random.Int()}`)
	sequences()
	p(`R sequences {Random.Int()}`)
	Random.popGenerator()

	-- the oracle's scene(true) ... scene(false) around states() and overrides(): a GameScene made
	-- without create(), with its groups
	local down = noScene.bareScene(J)
	states()
	down()

	Random.pushGenerator(4321)
	items()
	p(`R items {Random.Int()}`)
	missiles()
	p(`R missiles {Random.Int()}`)
	Random.popGenerator()

	down = noScene.bareScene(J)
	Random.pushGenerator(777)
	overrides()
	Random.popGenerator()
	down()
end

local ran = false
local runError: string? = nil
local function ensure()
	if not ran then
		ran = true
		local ok, err = xpcall(run, debug.traceback)
		if not ok then
			runError = tostring(err)
		end
	end
	check(runError == nil, `the port's run failed after {#got} lines: {runError}`)
end

local function words(s: string): { string }
	local out = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- a "~" line compares its numbers within 1e-3 (relative above 1)
local function sameLine(want: string, have: string): boolean
	if want == have then
		return true
	end
	if string.sub(want, 1, 1) ~= "~" then
		return false
	end
	local a, c = words(want), words(have)
	if #a ~= #c then
		return false
	end
	for i = 1, #a do
		if a[i] ~= c[i] then
			local x, y = tonumber(a[i]), tonumber(c[i])
			if x == nil or y == nil or math.abs(x - y) > 1e-3 * math.max(1, math.abs(x)) then
				return false
			end
		end
	end
	return true
end

-- the lines whose tag (first word) is one of `tags`, from both sides, compared in order
local function compare(tags: { string })
	ensure()
	local function pick(lines: { string }): { string }
		local out = {}
		for _, l in lines do
			if table.find(tags, string.match(l, "^(%S+)") :: string) then
				table.insert(out, l)
			end
		end
		return out
	end
	local want, have = pick(fixture), pick(got)
	check(#want > 0, "no lines in the fixture for " .. table.concat(tags, ","))
	local diffs = {}
	for i = 1, math.max(#want, #have) do
		if not sameLine(want[i] or "<none>", have[i] or "<none>") then
			table.insert(diffs, `line {i}:\n  want {want[i] or "<none>"}\n  have {have[i] or "<none>"}`)
			if #diffs >= 6 then
				break
			end
		end
	end
	check(#diffs == 0, `{#want} lines, differences:\n` .. table.concat(diffs, "\n"))
end

local tests = {}

tests["every sprite as constructed: texture, film, animations, shadow, blood, colour"] = function()
	compare({ "S", "A", "T" })
end

tests["scripted sequences: frames and callbacks in the original's order and timing"] = function()
	compare({ "B", "~B", "E" })
end

tests["the State visuals the sprite adds and removes, paused, invisibility and flash"] = function()
	compare({ "C" })
end

tests["ItemSpriteSheet and Icons: every constant and its frame, an ItemSprite of each image"] = function()
	compare({ "I", "IC", "IS", "IP" })
end

tests["Glowing, heap drops and a discarded item frame by frame"] = function()
	compare({ "G", "~D", "D" })
end

tests["MissileSprite: angle, spin, flip, velocity, flight time and landing"] = function()
	compare({ "M" })
end

tests["the subclasses' overrides: Trickster's dart, Goo's pump, Sentry's hover and zap, Imp, Ebony, sleep"] = function()
	compare({ "F", "FG", "E" })
end

tests["the generator after each part: the same draws"] = function()
	compare({ "R" })
end

tests.__cleanup = function()
	local Dungeon, Game, Camera = J.Dungeon, J.Game, J.Camera
	Dungeon.level = saved.level
	Dungeon.hero = saved.hero
	Dungeon.depth = saved.depth
	Camera.main = saved.camera
	Game.instance = saved.instance
	Game.elapsed = saved.elapsed
	Game.timeTotal = saved.timeTotal
end

return tests
