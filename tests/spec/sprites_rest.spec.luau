-- The rest of the sprites package (issue #94) against the original: every line of
-- tests/fixtures/sprites_rest.txt, printed by tools/oracle/SpritesRestOracle.java from the original's
-- sprite classes run headless (bash tools/oracle/run-sprites-rest.sh), is rebuilt here from the port
-- with the same calls, frame time and seeds, and must read the same:
-- - every sprite as constructed and each of its animations (fps, looped, frame rects), the bolt type
--   of the shamans, elementals and fists, and the variants a sprite switches between (Ward tiers,
--   DM-300 enraged and calm, the vault elemental's forms, the prismatic tint at eight times, the
--   vault skeleton, a crumpled ghoul's death);
-- - scripted sequences frame by frame, with each callback into the char, each call into a view
--   class (bolts, rays, lightning, splashes, sounds, GLog) and each emitter the sprite takes from the
--   scene (its factory, interval, quantity, place and flags): kicks and stabs, ranged shots, zaps,
--   summoning, charging, slams, enraging, crumpling, bobbing, the walls a spire hides, deaths.
-- The original's MagicMissile, Beam, Lightning, Splash and Sample are recording stubs in the oracle
-- (tools/oracle/stubs-sprites-rest) and recording fakes here; the particle factories, Speck, the
-- torch halo, GameScene's emitters and CellEmitter are the original's there and fakes here that keep
-- the same fields (no emitter is ever updated, so no particle is drawn on either side). A bolt or a
-- lightning lands when the sequence says so ("land"), on both sides. The mobs these sprites belong
-- to are not ported: the port's sprites meet them through J.opt, so the classes a sprite tests with
-- instanceof are faked here as Mobs, and the others are Rats with recording methods, as the oracle's
-- are subclasses of the real mobs with recording methods.
-- "R" lines are the generator's next number after a part: the draws were the same.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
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
for line in string.gmatch(fs.readFile("tests/fixtures/sprites_rest.txt"), "[^\r\n]+") do
	table.insert(fixture, line)
end

-- ---------------- printing as the oracle prints ----------------

local function f(v: number): string
	return Jm.fstr(f32(v))
end

local function b(v: any): string
	return tostring(v == true)
end

local function int(v: number): string
	return tostring(Jm.i32(v))
end

local function rect(r: any): string
	if r == nil then
		return "null"
	end
	return f(r.left) .. "," .. f(r.top) .. "," .. f(r.right) .. "," .. f(r.bottom)
end

-- the original's field names, and the port's (docs/PORTING.md section 9)
local FIELD = {
	idle = "_idle",
	attack = "_attack",
	operate = "_operate",
	zap = "_zap",
	die = "_die",
	crumple = "_crumple",
	charge = "_charge",
	slam = "_slam",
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

local frame = 0

-- a call into a recorded view class
local function fx(s: string)
	p(`F {frame} {s}`)
end

local function sprite(name: string, s: any, ...: string)
	p(
		`S {name} tex {s._texture.width}x{s._texture.height} raise {f(s.perspectiveRaise)} shadow {b(s.renderShadow)} {f(
			s.shadowWidth
		)} {f(s.shadowHeight)} {f(s.shadowOffset)} blood {int(s:blood())} size {f(s._width)} {f(s._height)} scale {f(
			s.scale.x
		)} {f(s.scale.y)} frame {rect(s:frame())} cur {s.curFrame} {animName(s, ...)} color {color(s)} flip {b(
			s.flipHorizontal
		)} ooffov {b(s.visibleOutOfFFOV)}`
	)
	local names = table.clone(ANIMS)
	for _, n in { ... } do
		table.insert(names, n)
	end
	for _, n in names do
		p(`A {name} {n} {anim(s[fieldOf(n)])}`)
	end
end

local E = f32(1 / 60)

local function step(g: any)
	J.Game.elapsed = E
	J.Game.timeTotal = f32(J.Game.timeTotal + E)
	frame += 1
	g:update()
end

local function ev(what: string)
	p(`E {frame} {what}`)
end

-- a frame of a scripted sequence
local function bline(label: string, s: any, ...: string)
	p(
		`B {label} {frame} {f(s.x)} {f(s.y)} {b(s.flipHorizontal)} {animName(s, ...)} {s.curFrame} {b(s.finished)} {b(
			s.paused
		)} {b(s.isMoving)} {color(s)} {f(s.shadowOffset)} {b(s.visible)} {b(s.exists)} {rect(s:frame())}`
	)
end

local function frames(label: string, g: any, s: any, n: number, ...: string)
	for _ = 1, n do
		step(g)
		bline(label, s, ...)
	end
end

-- the callbacks a bolt or a lightning would call when it lands, in the order they were made
local pending: { { cb: any } } = {}

local function land(label: string)
	local c = table.remove(pending, 1) :: any
	ev(`land {label} {b(c.cb ~= nil)}`)
	if c.cb ~= nil then
		c.cb()
	end
end

local function cb(what: string): () -> ()
	return function()
		ev("callback " .. what)
	end
end

-- ---------------- the view classes, faked as the oracle's stubs record them ----------------

-- the particle factories by name, with the original's lightMode ("L" lines)
local factoryName: { [any]: string } = {}
local lightModes: { [string]: boolean } = {}
for _, line in fixture do
	local n, v = string.match(line, "^L (%S+) (%S+)$")
	if n then
		lightModes[n] = v == "true"
	end
end
local factories: { [string]: any } = {}
local function fac(name: string): any
	local fa = factories[name]
	if fa == nil then
		check(lightModes[name] ~= nil, "no L line for " .. name)
		fa = make(J.Emitter.Factory)
		local light = lightModes[name]
		fa.lightMode = function()
			return light
		end
		factories[name] = fa
		factoryName[fa] = name
	end
	return fa
end

local fakes: { [string]: any } = {}

fakes.Speck = {
	-- Speck.java's constants
	HEALING = 0,
	STAR = 1,
	LIGHT = 2,
	QUESTION = 3,
	UP = 4,
	SCREAM = 5,
	BONE = 6,
	WOOL = 7,
	ROCK = 8,
	NOTE = 9,
	CHANGE = 10,
	HEART = 11,
	BUBBLE = 12,
	STEAM = 13,
	COIN = 14,
	DOWN = 15,
	DISCOVER = 101,
	EVOKE = 102,
	MASK = 103,
	CROWN = 104,
	RATTLE = 105,
	JET = 106,
	TOXIC = 107,
	CORROSION = 108,
	PARALYSIS = 109,
	DUST = 110,
	STENCH = 111,
	FORGE = 112,
	factory = function(t: number): any
		return fac(`Speck.factory({t})`)
	end,
}

local function particles(name: string, ...: string): any
	local cls = {}
	for _, k in { ... } do
		cls[k] = fac(name .. "." .. k)
	end
	return cls
end

local function makeParticles()
	fakes.ShadowParticle = particles("ShadowParticle", "UP", "CURSE", "MISSILE")
	fakes.ElmoParticle = particles("ElmoParticle", "FACTORY")
	fakes.FlameParticle = particles("FlameParticle", "FACTORY")
	fakes.SparkParticle = particles("SparkParticle", "STATIC")
	fakes.EarthParticle = particles("EarthParticle", "SMALL")
	fakes.BlastParticle = particles("BlastParticle", "FACTORY")
	fakes.LeafParticle = particles("LeafParticle", "LEVEL_SPECIFIC", "GENERAL")
	fakes.CorrosionParticle = particles("CorrosionParticle", "MISSILE")
	fakes.RainbowParticle = particles("RainbowParticle", "BURST")
	fakes.SnowParticle = particles("SnowParticle", "FACTORY")
	fakes.MagicMissile.MagicParticle = particles("MagicMissile.MagicParticle", "FACTORY", "ATTRACTING")
	fakes.MagicMissile.WardParticle = particles("MagicMissile.WardParticle", "UP")
end

-- MagicMissile: the constants of the original, the bolt recorded and its callback kept
fakes.MagicMissile = {
	MAGIC_MISSILE = 0,
	FROST = 1,
	FIRE = 2,
	CORROSION = 3,
	FOLIAGE = 4,
	FORCE = 5,
	BEACON = 6,
	SHADOW = 7,
	RAINBOW = 8,
	EARTH = 9,
	WARD = 10,
	SHAMAN_RED = 11,
	SHAMAN_BLUE = 12,
	SHAMAN_PURPLE = 13,
	SHAMAN_ELMO = 14,
	ELMO = 15,
	POISON = 16,
	LIGHT_MISSILE = 17,
	SPECK = 1000,
	boltFromChar = function(_group: any, type: number, from: any, to: number, callback: any): any
		fx(`MagicMissile.boltFromChar {type} {f(from.x)} {f(from.y)} {to} {b(callback ~= nil)}`)
		table.insert(pending, { cb = callback })
		return nil
	end,
}

-- Beam and its rays: an Image recording its ends and the colour it is lit with
local Beam = Class.new("spec.Beam", J.Image)
function Beam:init(kind: string, s: any, e: any)
	J.Image.init(self)
	fx(`Beam.{kind} {f(s.x)} {f(s.y)} {f(e.x)} {f(e.y)}`)
end
function Beam:hardlight(r: number, ...: any)
	J.Image.hardlight(self, r, ...)
	-- hardlight(int color), which the port's Visual hands on as three floats
	if select("#", ...) == 0 then
		fx(`Beam.hardlight {int(r)}`)
	end
end
for _, kind in { "DeathRay", "LightRay", "HealthRay" } do
	local ray = Class.new("spec.Beam$" .. kind, Beam)
	function ray:init(s: any, e: any)
		Beam.init(self, kind, s, e)
	end
	Beam[kind] = ray
end
fakes.Beam = Beam

-- Lightning: a Group recording its ends; its callback kept
local Lightning = Class.new("spec.Lightning", J.Group)
local function lightningEnd(o: any): string
	if type(o) == "table" then
		return f(o.x) .. "," .. f(o.y)
	end
	return tostring(o)
end
function Lightning:init(from: any, to: any, callback: any)
	J.Group.init(self)
	fx(`Lightning {lightningEnd(from)} {lightningEnd(to)} {b(callback ~= nil)}`)
	table.insert(pending, { cb = callback })
end
fakes.Lightning = Lightning

fakes.Splash = {
	-- at(p, color, n), at(p, dir, cone, color, n), at(p, dir, cone, color, n, interval)
	at = function(pt: any, a: number, b_: number, c: number?, d: number?, e: number?)
		if c == nil then
			fx(`Splash.at {f(pt.x)} {f(pt.y)} {int(a)} {b_}`)
		elseif e == nil then
			fx(`Splash.at {f(pt.x)} {f(pt.y)} {f(a)} {f(b_)} {int(c)} {d}`)
		else
			fx(`Splash.at {f(pt.x)} {f(pt.y)} {f(a)} {f(b_)} {int(c)} {d} {f(e)}`)
		end
	end,
	around = function(v: any, color_: number, n: number)
		fx(`Splash.around {f(v.x)} {f(v.y)} {int(color_)} {n}`)
	end,
}

-- Sample: the four-argument play, as the original's shorter overloads reach it
fakes.Sample = {
	INSTANCE = {
		play = function(_self: any, id: string, a: number?, c: number?, d: number?): number
			local l, r, pitch
			if a == nil then
				l, r, pitch = 1, 1, 1
			elseif c == nil then
				l, r, pitch = a, a, 1
			elseif d == nil then
				l, r, pitch = a, a, c
			else
				l, r, pitch = a, c, d
			end
			fx(`Sample.play {id} {f(l)} {f(r)} {f(pitch)}`)
			return -1
		end,
	},
}

fakes.Music = {
	INSTANCE = {
		paused = function(): boolean
			return false
		end,
	},
}

-- PixelScene.shake and align: PixelScene.java's lines
fakes.PixelScene = {
	align = function(camera: any, pos: number): number
		return f32(Jm.round(f32(pos * camera._zoom)) / camera._zoom)
	end,
	shake = function(magnitude: number, duration: number)
		magnitude = f32(magnitude * J.SPDSettings.screenShake())
		J.Camera.main:shake(magnitude, duration)
	end,
}

-- TorchHalo: a Visual (the oracle reads its colour and visibility only)
local TorchHalo = Class.new("spec.TorchHalo", J.Visual)
function TorchHalo:init(target: any)
	J.Visual.init(self, 0, 0, 0, 0)
	self.target = target
end
function TorchHalo:radius(_value: number) end
function TorchHalo:putOut() end
fakes.TorchHalo = TorchHalo

-- GameScene: up with its emitters and effects groups, or down (no scene)
local sceneUp = false
local emittersGroup: any = nil
local effectsGroup: any = nil
fakes.GameScene = {
	emitter = function(): any
		if not sceneUp then
			return nil
		end
		local e = emittersGroup:recycle(J.Emitter)
		e:revive()
		return e
	end,
	effect = function(v: any)
		if sceneUp then
			effectsGroup:add(v)
		end
	end,
	updateMap = function(_cell: number) end,
	-- add(CharHealthIndicator): the scene's health indicators, which the sprites' dumps leave out
	add = function(_indicator: any) end,
	ripple = function(_pos: number) end,
	sortMobSprites = function() end,
}

-- CellEmitter.get: CellEmitter.java's lines
fakes.CellEmitter = {
	get = function(cell: number): any
		local p_ = J.DungeonTilemap.tileToWorld(cell)
		local emitter = fakes.GameScene.emitter()
		emitter:pos(p_.x, p_.y, J.DungeonTilemap.SIZE, J.DungeonTilemap.SIZE)
		return emitter
	end,
}

-- ---------------- the mobs the sprites meet, which are not ported ----------------

-- a mob class a sprite tests with instanceof: a Mob of its own
local function mobClass(name: string): any
	local cls = Class.new("spec." .. name, J.Mob)
	fakes[name] = cls
	return cls
end

local Pylon = mobClass("Pylon")
function Pylon:init()
	J.Mob.init(self)
	self.alignment = J.Char.Alignment.NEUTRAL -- Pylon.java's
end
local GnollGuard = mobClass("GnollGuard")
function GnollGuard:hasSapper(): boolean
	return true
end
local GnollGeomancer = mobClass("GnollGeomancer")
function GnollGeomancer:hasSapper(): boolean
	return true
end
GnollGeomancer.RockArmor = Class.new("spec.GnollGeomancer$RockArmor", J.Buff)
local CrystalGuardian = mobClass("CrystalGuardian")
function CrystalGuardian:recovering(): boolean
	return self.rec
end
local Necromancer = mobClass("Necromancer")
local DM300 = mobClass("DM300")
function DM300:isSupercharged(): boolean
	return self.supercharged == true
end
local Golem = mobClass("Golem")
local VaultBossElemental = mobClass("VaultBossElemental")
-- the real mob's form enum (ported in #148), which the sprite asks the mob's class for
local Form = J.get("spd/actors/mobs/quest/vault/VaultBossElemental").ElementalForm
VaultBossElemental.ElementalForm = Form
function VaultBossElemental:curForm(): any
	return self.form
end

local EVENTS = {
	onAttackComplete = "attackComplete",
	onOperateComplete = "operateComplete",
	onMotionComplete = "motionComplete",
	next = "next",
	onZapComplete = "zapComplete",
	shootWeb = "shootWeb",
	onSlamComplete = "slamComplete",
	deathGaze = "deathGaze",
}

-- a char made as the oracle's mob(): on a generator of its own, wandering, at pos, with the named
-- methods recording their calls
local function recMob(cls: any, pos: number, ...: string): any
	J.Random.pushGenerator(7)
	local ch = make(cls)
	J.Random.popGenerator()
	ch.pos = pos
	ch.state = ch.WANDERING
	for _, m in { ... } do
		local what = EVENTS[m]
		ch[m] = function()
			ev(what)
		end
	end
	return ch
end

-- the oracle's RecRat
local function recRat(pos: number): any
	return recMob(J.Rat, pos, "onAttackComplete", "onOperateComplete", "onMotionComplete", "next")
end

local level: any
local hero: any

-- ---------------- S, A, K: the sprites as constructed ----------------

local function sprites()
	local opt = J.opt
	local function s(name: string, ...: string): any
		local sp = make(opt(name))
		sprite(name, sp, ...)
		return sp
	end
	s("AcidicSprite")
	s("BatSprite")
	s("BlacksmithSprite")
	s("BruteSprite")
	for _, c in { "Blue", "Green", "Red" } do
		s("CrystalGuardianSprite$" .. c, "crumple")
	end
	for _, c in { "Blue", "Green", "Red" } do
		s("CrystalSpireSprite$" .. c)
	end
	for _, c in { "Blue", "Green", "Red" } do
		s("CrystalWispSprite$" .. c)
	end
	s("DM100Sprite")
	s("DM100Sprite$Vault")
	s("DM200Sprite")
	s("DM200Sprite$Vault")
	s("DM201Sprite")
	s("DM300Sprite", "charge", "slam")
	s("EarthGuardianSprite")
	for _, c in { "Fire", "NewbornFire", "Frost", "Shock", "Chaos" } do
		local sp = s("ElementalSprite$" .. c)
		p(`K ElementalSprite${c} {sp.boltType}`)
	end
	s("EyeSprite", "charging")
	for _, c in { "Burning", "Soiled", "Rotting", "Rusted", "Bright", "Dark" } do
		local sp = s("FistSprite$" .. c)
		p(`K FistSprite${c} {sp.boltType}`)
	end
	s("FungalCoreSprite")
	s("FungalSentrySprite")
	s("FungalSpinnerSprite")
	s("GhoulSprite", "crumple")
	s("GnollGeomancerSprite")
	s("GnollGuardSprite")
	s("GnollSapperSprite")
	s("GolemSprite")
	s("GuardSprite")
	s("KingSprite")
	s("LarvaSprite")
	s("LotusSprite")
	s("MonkSprite", "kick")
	s("NecromancerSprite", "charging")
	s("NewbornElementalSprite")
	s("PrismaticSprite")
	s("PylonSprite", "activeIdle")
	s("RipperSprite", "stab", "prep", "leap")
	s("RotHeartSprite")
	s("RotLasherSprite")
	s("ScorpioSprite")
	s("SeniorSprite", "kick")
	for _, c in { "Red", "Blue", "Purple", "Vault" } do
		local sp = s("ShamanSprite$" .. c)
		p(`K ShamanSprite${c} {sp.boltType}`)
	end
	s("ShieldedSprite")
	s("SkeletonSprite")
	s("SkeletonSprite$Vault")
	s("SpawnerSprite")
	s("SpectralNecromancerSprite", "charging")
	s("SpinnerSprite")
	s("SuccubusSprite")
	s("TenguSprite")
	s("TormentedSpiritSprite")
	s("UndeadSprite")
	s("VaultBossElementalSprite")
	s("VaultMirrorSprite")
	s("VaultTokenDoorSprite")
	s("WandmakerSprite")
	s("WardSprite")
	s("WarlockSprite")
	s("YogSprite")
end

-- ---------------- T: the variants a sprite switches between ----------------

local function variants()
	local ward = make(J.WardSprite)
	for t = 1, 6 do
		ward:updateTier(t)
		p(
			`T ward {t} {anim(ward._idle)} | {anim(ward._die)} | {f(ward.shadowWidth)} {f(ward.shadowHeight)} {f(
				ward.perspectiveRaise
			)} {color(ward)} {rect(ward:frame())}`
		)
	end
	ward:linkVisuals(make(J.Rat))
	p(`T ward linkVisuals {anim(ward._idle)}`)

	local dm = make(J.DM300Sprite)
	dm:updateChargeState(true)
	p(
		`T dm300 enraged {anim(dm._idle)} | {anim(dm.run)} | {anim(dm._attack)} | {anim(dm._zap)} | {animName(
			dm,
			"charge",
			"slam"
		)}`
	)
	dm:charge()
	dm:updateChargeState(false)
	p(`T dm300 calm {anim(dm._idle)} | {animName(dm, "charge", "slam")}`)

	for i = 0, 5 do
		local v = make(J.VaultBossElementalSprite)
		p(`T vault random {i} {rect(v:frame())} {int(v:blood())}`)
	end
	local v = make(J.VaultBossElementalSprite)
	for _, form in { Form.FROST, Form.SHOCK, Form.FIRE } do
		v:setForm(form)
		p(`T vault {form:name()} {anim(v._idle)} | {anim(v._die)} | {anim(v._operate)} | {int(v:blood())}`)
	end

	local saved = J.Game.timeTotal
	for _, t in { 0, 1.5, 2.75, 4, 5.5, 7.25, 8.9, 12.6 } do
		J.Game.timeTotal = f32(t)
		local ps = make(J.PrismaticSprite)
		p(`T prismatic {f(t)} {color(ps)}`)
	end
	J.Game.timeTotal = saved

	local sk = make(J.SkeletonSprite.Vault)
	p(`T skeleton vault {rect(sk:frame())} {f(sk._height)}`)
	local gh = make(J.GhoulSprite)
	gh:crumple()
	gh:die()
	p(`T ghoul crumpled die {anim(gh._die)} | {animName(gh, "crumple")}`)
	gh = make(J.GhoulSprite)
	gh:die()
	p(`T ghoul die {anim(gh._die)}`)
end

-- ---------------- B, E, F, X, V: scripted sequences ----------------

local g: any
local seen = 0

local function emitterLine(e: any, owner: any): string
	if e == nil then
		return "null"
	end
	local target = if e.target == nil then "null" elseif e.target == owner then "self" else "other"
	local name = if e.factory == nil then "null" else (factoryName[e.factory] or "other")
	return `{name} {b(e.on)} {b(e.started)} {b(e.autoKill)} {b(e.fillTarget)} {f(e.x)} {f(e.y)} {f(e.width)} {f(
		e.height
	)} {target} {f(e.interval)} {e.quantity} {b(e.lightMode)} {b(e.visible)} {b(e.exists)}`
end

-- the emitters taken from the scene since the last call
local function xs(label: string, owner: any)
	local members = emittersGroup.members
	while seen < members:size() do
		p(`X {label} {frame} {emitterLine(members:get(seen), owner)}`)
		seen += 1
	end
end

-- one emitter a sprite keeps
local function x(label: string, e: any, owner: any)
	p(`X {label} {frame} {emitterLine(e, owner)}`)
end

local function shake()
	local c = J.Camera.main
	p(`V shake {f(c.shakeMagX)} {f(c.shakeMagY)} {f(c.shakeTime)} {f(c.shakeDuration)}`)
end

local function linked(label: string, s: any, ch: any, ...: string): any
	g:add(s)
	s:link(ch)
	bline(label, s, ...)
	xs(label, s)
	return s
end

-- sprites whose own code is a die, a link or an onComplete
local function simple()
	local State = J.CharSprite.State
	local guard = linked("guard", make(J.GuardSprite), recRat(50))
	guard:die()
	bline("guard", guard)
	xs("guard", guard)
	frames("guard", g, guard, 3)

	local succ = linked("succubus", make(J.SuccubusSprite), recRat(51))
	succ:die()
	xs("succubus", succ)

	local door = linked("door", make(J.VaultTokenDoorSprite), recRat(52))
	p(`V door {b(door.renderShadow)} {f(door.perspectiveRaise)} {b(door.visibleOutOfFFOV)}`)

	local sapper = linked("sapper", make(J.GnollSapperSprite), recRat(53))
	sapper:zap(55)
	frames("sapper", g, sapper, 16)

	local larva = linked("larva", make(J.LarvaSprite), recRat(54))
	larva:die()
	frames("larva", g, larva, 2)

	local undead = linked("undead", make(J.UndeadSprite), recRat(55))
	undead:die()
	xs("undead", undead)
	level.heroFOV[56] = false
	local undead2 = linked("undead2", make(J.UndeadSprite), recRat(56))
	undead2:die()
	xs("undead2", undead2)
	level.heroFOV[56] = true

	local yog = linked("yog", make(J.YogSprite), recRat(57))
	p(`V yog {b(yog.renderShadow)}`)
	yog:die()

	local mirror = linked("vaultMirror", make(J.VaultMirrorSprite), recRat(58))
	mirror:turnTo(58, 57)
	p(`V vaultMirror {b(mirror.flipHorizontal)} {b(mirror.renderShadow)}`)

	local sk = linked("skeleton", make(J.SkeletonSprite), recRat(59))
	sk:die()
	xs("skeleton", sk)
	local skv = linked("skeletonVault", make(J.SkeletonSprite.Vault), recRat(60))
	skv:die()
	xs("skeletonVault", skv)

	local ghoul = linked("ghoul", make(J.GhoulSprite), recRat(61), "crumple")
	ghoul:add(State.PARALYSED)
	ghoul:crumple()
	frames("ghoul", g, ghoul, 6, "crumple")
	ghoul:die()
	frames("ghoul", g, ghoul, 8, "crumple")

	local newborn = linked("newborn", make(J.NewbornElementalSprite), recRat(62))
	step(g)
	xs("newborn", newborn)
	p(`V newborn {b(newborn.burning ~= nil)}`)
	newborn:die()
	p(`V newborn {b(newborn.burning ~= nil)}`)

	local maker = linked("wandmaker", make(J.WandmakerSprite), recRat(63))
	step(g)
	p(`V wandmaker {b(maker.shield ~= nil)}`)
	maker:die()
	xs("wandmaker", maker)

	local heart = linked("rotHeart", make(J.RotHeartSprite), recRat(64))
	x("rotHeart cloud", heart.cloud, heart)
	heart:turnTo(64, 62)
	frames("rotHeart", g, heart, 2)
	heart:die()
	x("rotHeart cloud", heart.cloud, heart)

	local pylon = make(J.PylonSprite)
	local pc = recMob(Pylon, 65, "onAttackComplete")
	pc.alignment = J.Char.Alignment.ENEMY
	linked("pylon", pylon, pc, "activeIdle")
	pylon:attack(66)
	frames("pylon", g, pylon, 3, "activeIdle")
	pylon:die()
	xs("pylon", pylon)
	bline("pylon", pylon, "activeIdle")
	local pylon2 = linked("pylon2", make(J.PylonSprite), recMob(Pylon, 67, "onAttackComplete"), "activeIdle")
	p(`V pylon2 {animName(pylon2, "activeIdle")}`)

	local cg = make(J.CrystalGuardianSprite.Green)
	local rg = recMob(CrystalGuardian, 68)
	rg.rec = true
	linked("guardian", cg, rg, "crumple")
	cg:endCrumple()
	bline("guardian", cg, "crumple")
	cg:endCrumple()
	rg.rec = false
	local cg2 = linked("guardian2", make(J.CrystalGuardianSprite.Red), rg, "crumple")
	cg2:crumple()
	bline("guardian2", cg2, "crumple")
end

-- sprites with their own attacks: kicks, stabs, leaps, ranged shots
local function melee()
	local State = J.CharSprite.State
	local monk = linked("monk", make(J.MonkSprite), recRat(50), "kick")
	for _ = 1, 4 do
		monk:attack(51)
		frames("monk", g, monk, 20, "kick")
	end
	local senior = linked("senior", make(J.SeniorSprite), recRat(52), "kick")
	for _ = 1, 4 do
		senior:attack(51)
		frames("senior", g, senior, 20, "kick")
	end

	local ripper = linked("ripper", make(J.RipperSprite), recRat(53), "stab", "prep", "leap")
	for _ = 1, 3 do
		ripper:attack(54)
		frames("ripper", g, ripper, 20, "stab", "prep", "leap")
	end
	ripper:leapPrep(51)
	bline("ripper", ripper, "stab", "prep", "leap")
	ripper:jump(53, 51, cb("leap"))
	frames("ripper", g, ripper, 12, "stab", "prep", "leap")

	local scorpio = linked("scorpio", make(J.ScorpioSprite), recRat(74))
	scorpio:attack(75)
	frames("scorpio", g, scorpio, 16)
	scorpio:attack(78)
	frames("scorpio", g, scorpio, 30)
	local acidic = linked("acidic", make(J.AcidicSprite), recRat(86))
	acidic:attack(26)
	frames("acidic", g, acidic, 30)

	local sentry = linked("fungalSentry", make(J.FungalSentrySprite), recRat(76))
	sentry:attack(77)
	frames("fungalSentry", g, sentry, 4)
	sentry:attack(79)
	frames("fungalSentry", g, sentry, 4)
	land("fungalSentry")
	sentry:turnTo(76, 74)
	bline("fungalSentry", sentry)

	local tengu = make(J.TenguSprite)
	bline("tengu", tengu)
	local tc = recRat(87)
	linked("tengu", tengu, tc)
	frames("tengu", g, tengu, 8)
	tc.pos = 89
	tengu:move(87, 89)
	bline("tengu", tengu)
	frames("tengu", g, tengu, 8)
	tengu:attack(90)
	frames("tengu", g, tengu, 16)
	tengu:attack(65)
	frames("tengu", g, tengu, 40)
	tengu:attack(90)
	step(g)
	tengu:add(State.PARALYSED)
	frames("tengu", g, tengu, 12)
	tengu:remove(State.PARALYSED)

	local fistRec = { "onZapComplete", "onAttackComplete" }
	local fist = linked("fist", make(J.FistSprite.Soiled), recMob(J.Rat, 92, table.unpack(fistRec)))
	x("fist particles", fist.particles, fist)
	fist:attack(93)
	frames("fist", g, fist, 24)
	shake()
	fist:zap(20)
	frames("fist", g, fist, 24)
	land("fist")
	local bright = linked("bright", make(J.FistSprite.Bright), recMob(J.Rat, 94, table.unpack(fistRec)))
	bright:zap(30)
	frames("bright", g, bright, 24)
	bright:die()
	x("bright particles", bright.particles, bright)
	bright:kill()
	x("bright particles", bright.particles, bright)
	for _, c in { "Burning", "Rotting", "Rusted", "Dark" } do
		local s = make(J.FistSprite[c])
		linked("fists", s, recMob(J.Rat, 95, table.unpack(fistRec)))
		x("fists " .. c, s.particles, s)
	end
end

-- sprites that zap: bolts, rays and lightning
local function zappers()
	local function zapper(pos: number): any
		return recMob(J.Rat, pos, "onZapComplete")
	end
	local warlock = linked("warlock", make(J.WarlockSprite), zapper(50))
	warlock:zap(53)
	frames("warlock", g, warlock, 14)
	land("warlock")

	for _, c in { "Red", "Blue", "Purple", "Vault" } do
		local s = make(J.ShamanSprite[c])
		linked("shaman", s, zapper(51))
		s:zap(49)
		frames("shaman", g, s, 14)
		land("shaman")
	end

	local spinner = linked("spinner", make(J.SpinnerSprite), recMob(J.Rat, 52, "shootWeb"))
	spinner:zap(55)
	frames("spinner", g, spinner, 24)
	land("spinner")
	local fspinner = linked("fungalSpinner", make(J.FungalSpinnerSprite), recMob(J.Rat, 53, "shootWeb"))
	fspinner:zap(56)
	frames("fungalSpinner", g, fspinner, 24)
	land("fungalSpinner")

	local dm200 = linked("dm200", make(J.DM200Sprite), zapper(54))
	dm200:zap(58)
	frames("dm200", g, dm200, 20)
	land("dm200")
	dm200:die()
	xs("dm200", dm200)
	local dm200v = linked("dm200v", make(J.DM200Sprite.Vault), zapper(55))
	dm200v:zap(30)
	land("dm200v")
	local dm201 = linked("dm201", make(J.DM201Sprite), zapper(56))
	dm201:zap(59)
	frames("dm201", g, dm201, 20)
	land("dm201")
	dm201:die()
	xs("dm201", dm201)

	local target = recRat(70)
	local ts = make(J.RatSprite)
	g:add(ts)
	ts:link(target)
	J.Actor.add(target)
	local dm100 = linked("dm100", make(J.DM100Sprite), recRat(67))
	dm100:zap(70)
	frames("dm100", g, dm100, 14)
	land("dm100")
	dm100:zap(64)
	frames("dm100", g, dm100, 14)
	land("dm100")
	dm100:die()
	xs("dm100", dm100)
	local dm100v = linked("dm100v", make(J.DM100Sprite.Vault), recRat(69))
	dm100v:zap(66)
	land("dm100v")

	local golem = linked("golem", make(J.GolemSprite), recMob(Golem, 72, "onZapComplete"))
	x("golem tele", golem._teleParticles, golem)
	golem:teleParticles(true)
	x("golem tele", golem._teleParticles, golem)
	golem:zap(75)
	x("golem tele", golem._teleParticles, golem)
	frames("golem", g, golem, 16)
	land("golem")
	golem:die()
	frames("golem", g, golem, 24)
	xs("golem", golem)
	local golem2 = linked("golem2", make(J.GolemSprite), recRat(73))
	golem2:zap(75)
	land("golem2")

	local eyeRec = { "deathGaze", "next" }
	local eye = linked("eye", make(J.EyeSprite), recMob(J.Rat, 80, table.unpack(eyeRec)), "charging")
	x("eye charge", eye.chargeParticles, eye)
	eye:charge(70)
	x("eye charge", eye.chargeParticles, eye)
	frames("eye", g, eye, 3, "charging")
	eye:zap(70)
	x("eye charge", eye.chargeParticles, eye)
	frames("eye", g, eye, 20, "charging")
	eye:zap(84)
	frames("eye", g, eye, 20, "charging")
	local charged = recMob(J.Rat, 81, table.unpack(eyeRec))
	charged.beamCharged = true
	local eye2 = linked("eye2", make(J.EyeSprite), charged, "charging")
	x("eye2 charge", eye2.chargeParticles, eye2)
	eye2:die()
	frames("eye2", g, eye2, 30, "charging")
	x("eye2 charge", eye2.chargeParticles, eye2)

	for _, c in { "Fire", "NewbornFire", "Frost", "Shock", "Chaos" } do
		local s = make(J.ElementalSprite[c])
		local n = "elemental " .. c
		linked(n, s, zapper(82))
		x(n, s.particles, s)
		s:zap(46)
		frames(n, g, s, 14)
		if #pending > 0 then
			land(n)
		end
		s:die()
		x(n, s.particles, s)
	end

	J.Actor.remove(target)
end

-- sprites that keep emitters of their own
local function emitting()
	local guard = linked("gnollGuard", make(J.GnollGuardSprite), recMob(GnollGuard, 50))
	x("gnollGuard armor", guard.earthArmor, guard)
	guard:loseArmor()
	x("gnollGuard armor", guard.earthArmor, guard)
	guard:setupArmor()
	guard:die()
	x("gnollGuard armor", guard.earthArmor, guard)
	xs("gnollGuard", guard)
	local guard2 = linked("gnollGuard2", make(J.GnollGuardSprite), recRat(51))
	x("gnollGuard2 armor", guard2.earthArmor, guard2)

	local geo = recMob(GnollGeomancer, 52)
	local gs = linked("geomancer", make(J.GnollGeomancerSprite), geo)
	x("geomancer armor", gs.earthArmor, gs)
	p(`V geomancer {b(gs.isStatue)} {int(gs:blood())}`)
	J.Buff.affect(geo, GnollGeomancer.RockArmor)
	gs:idle()
	p(`V geomancer {b(gs.isStatue)} {int(gs:blood())} {anim(gs._idle)}`)
	local gs2 = linked("geomancer2", make(J.GnollGeomancerSprite), geo)
	p(`V geomancer2 {b(gs2.isStatue)} {anim(gs2._idle)}`)
	J.Buff.detach(geo, GnollGeomancer.RockArmor)
	gs2:zap(54)
	frames("geomancer2", g, gs2, 16)
	p(`V geomancer2 {b(gs2.isStatue)} {anim(gs2._idle)}`)
	gs2:kill()
	x("geomancer2 armor", gs2.earthArmor, gs2)

	local lotus = recMob(J.WandOfRegrowth.Lotus, 53)
	lotus.wandLvl = 1
	level.solid[54] = true
	local ls = linked("lotus", make(J.LotusSprite), lotus)
	level.solid[54] = false
	ls.visible = false
	step(g)
	bline("lotus", ls)
	ls:turnTo(53, 50)
	ls:die()
	p(`V lotus {b(ls.grassVfx == nil)}`)
	local ls2 = linked("lotus2", make(J.LotusSprite), recRat(55))
	p(`V lotus2 {b(ls2.grassVfx == nil)}`)

	local still = make(J.Group)
	local smith = make(J.BlacksmithSprite)
	still:add(smith)
	smith:link(recRat(44))
	bline("blacksmith", smith)
	for _ = 1, 60 do
		J.Game.elapsed = E
		J.Game.timeTotal = f32(J.Game.timeTotal + E)
		frame += 1
		smith:update()
	end
	x("blacksmith emitter", smith._emitter, smith)

	local boss = make(J.VaultBossElementalSprite)
	local vb = recMob(VaultBossElemental, 57, "onZapComplete")
	vb.form = Form.SHOCK
	linked("vaultBoss", boss, vb)
	x("vaultBoss particles", boss.particles, boss)
	p(`V vaultBoss {int(boss:blood())} {b(boss.doorLockVfx == nil)}`)
	boss:zap(54)
	frames("vaultBoss", g, boss, 14)
	land("vaultBoss")
	boss:setForm(Form.FROST)
	xs("vaultBoss", boss)
	boss:zap(56)
	boss:setForm(Form.FIRE)
	xs("vaultBoss", boss)
	boss:zap(58)
	land("vaultBoss")
	vb.form = Form.FROST
	boss:updateForm()
	p(`V vaultBoss {int(boss:blood())}`)
	boss:die()
	x("vaultBoss particles", boss.particles, boss)
	local boss2 = linked("vaultBoss2", make(J.VaultBossElementalSprite), recRat(59))
	p(`V vaultBoss2 {int(boss2:blood())}`)
end

-- the necromancers: summoning, charging, finishing and cancelling
local function summoners()
	local nc = recMob(Necromancer, 50, "onZapComplete")
	nc.summoning = true
	nc.summoningPos = 52
	local ns = linked("necro", make(J.NecromancerSprite), nc, "charging")
	frames("necro", g, ns, 30, "charging")
	level.heroFOV[52] = false
	step(g)
	x("necro bones", ns.summoningBones, ns)
	level.heroFOV[52] = true
	step(g)
	ns:finishSummoning()
	x("necro bones", ns.summoningBones, ns)
	bline("necro", ns, "charging")
	nc.summoning = false
	ns:zap(53)
	frames("necro", g, ns, 30, "charging")
	ns:cancelSummoning()
	-- a summon cancelled, then finished in view: the bones neither rattle nor burst
	nc.summoning = true
	ns:zap(52)
	xs("necro", ns)
	x("necro bones", ns.summoningBones, ns)
	ns:cancelSummoning()
	ns:finishSummoning()
	x("necro bones", ns.summoningBones, ns)
	bline("necro", ns, "charging")
	nc.summoning = false
	ns:die()
	local ns2 = linked("necro2", make(J.NecromancerSprite), recRat(51), "charging")
	ns2:zap(53)
	frames("necro2", g, ns2, 30, "charging")

	local sc = recMob(Necromancer, 60, "onZapComplete")
	sc.summoning = true
	sc.summoningPos = 62
	local ss = linked("spectral", make(J.SpectralNecromancerSprite), sc, "charging")
	frames("spectral", g, ss, 30, "charging")
	x("spectral particles", ss.summoningParticles, ss)
	ss:finishSummoning()
	p(`V spectral {b(ss.summoningParticles == nil)}`)
	xs("spectral", ss)
	level.heroFOV[62] = false
	ss:zap(62)
	local hidden = ss.summoningParticles
	ss:finishSummoning()
	x("spectral hidden", hidden, ss)
	level.heroFOV[62] = true
	ss:zap(62)
	ss:cancelSummoning()
	p(`V spectral {b(ss.summoningParticles == nil)}`)
	sc.summoning = false
	ss:zap(63)
	frames("spectral", g, ss, 30, "charging")
	ss:kill()
end

-- DM-300: enrage, charge, slam, vent and its death
local function bosses()
	local dc = recMob(DM300, 50, "onZapComplete", "onSlamComplete", "onAttackComplete")
	dc.supercharged = false
	local dm = linked("dm300", make(J.DM300Sprite), dc, "charge", "slam")
	x("dm300 sparks", dm.superchargeSparks, dm)
	dm:updateChargeState(true)
	x("dm300 sparks", dm.superchargeSparks, dm)
	dm:charge()
	frames("dm300", g, dm, 4, "charge", "slam")
	dm:slam(52)
	shake()
	frames("dm300", g, dm, 16, "charge", "slam")
	dm:zap(53)
	frames("dm300", g, dm, 20, "charge", "slam")
	land("dm300")
	dm:updateChargeState(false)
	dm:die()
	x("dm300 sparks", dm.superchargeSparks, dm)
	frames("dm300", g, dm, 70, "charge", "slam")
	xs("dm300", dm)
	dc.supercharged = true
	local dm2 = linked("dm300b", make(J.DM300Sprite), dc, "charge", "slam")
	x("dm300b sparks", dm2.superchargeSparks, dm2)
	dm2:kill()
	x("dm300b sparks", dm2.superchargeSparks, dm2)
end

-- sprites that bob up and down: the spawner, the wards, the wisps; the prismatic image
local function floating()
	local spawner = linked("spawner", make(J.SpawnerSprite), recRat(50))
	frames("spawner", g, spawner, 20)
	spawner:bloodBurstA(make(J.PointF, 10, 10), 3)
	spawner:die()
	bline("spawner", spawner)
	spawner:bloodBurstA(make(J.PointF, 10, 10), 3)

	for tier = 1, 6 do
		local wc = recMob(J.WandOfWarding.Ward, 60 + tier, "onZapComplete")
		wc.tier = tier
		wc.totalZaps = if tier == 2 then 1 else 0
		local ws = linked("ward" .. tier, make(J.WardSprite), wc)
		frames("ward" .. tier, g, ws, 4)
		if tier == 1 then
			wc.totalZaps = 1
			ws:resetColor()
			bline("ward1", ws)
		end
		if tier == 3 then
			ws:zap(20)
			xs("ward3", ws)
			frames("ward3", g, ws, 3)
		end
		if tier == 5 then
			ws:die()
			xs("ward5", ws)
			frames("ward5", g, ws, 130)
		end
	end
	local plain = linked("wardPlain", make(J.WardSprite), recRat(70))
	frames("wardPlain", g, plain, 2)

	local wisp = linked("wisp", make(J.CrystalWispSprite.Green), recMob(J.Rat, 72, "onZapComplete", "onAttackComplete"))
	local light = wisp.light_
	p(`V wisp light {color(light)} {b(light.visible)}`)
	frames("wisp", g, wisp, 6)
	wisp:attack(73)
	frames("wisp", g, wisp, 20)
	p(`V wisp light {color(light)}`)
	wisp:zap(84)
	frames("wisp", g, wisp, 20)
	p(`V wisp light {color(light)}`)
	wisp:point(make(J.PointF, 40, 50))
	frames("wisp", g, wisp, 2)
	wisp:die()
	frames("wisp", g, wisp, 4)
	wisp:kill()

	local pi = recMob(J.Rat, 74)
	pi.armTier = 3
	local ps = linked("prismatic", make(J.PrismaticSprite), pi)
	p(`V prismatic {anim(ps._idle)}`)
	frames("prismatic", g, ps, 4)
	ps:flash()
	frames("prismatic", g, ps, 6)
end

-- a HashSet<Integer> as a TreeSet prints it
local function sorted(set: any): string
	local out = {}
	for _, v in set do
		table.insert(out, v)
	end
	table.sort(out)
	local parts = {}
	for _, v in out do
		table.insert(parts, tostring(v))
	end
	return "[" .. table.concat(parts, ", ") .. "]"
end

local function skip()
	p(`V skip {sorted(J.DungeonWallsTilemap.skipCells)} {sorted(J.RaisedTerrainTilemap.skipCells)}`)
end

-- sprites that hide the walls above them (no scene up, as in the oracle)
local function walls()
	J.DungeonWallsTilemap.skipCells:clear()
	J.RaisedTerrainTilemap.skipCells:clear()
	local core = linked("fungalCore", make(J.FungalCoreSprite), recRat(51))
	frames("fungalCore", g, core, 1)
	skip()
	core.visible = false
	frames("fungalCore", g, core, 1)
	skip()
	core.visible = true
	frames("fungalCore", g, core, 1)
	core:die()
	skip()

	local sc = recRat(64)
	local spire = linked("spire", make(J.CrystalSpireSprite.Blue), sc)
	frames("spire", g, spire, 1)
	skip()
	sc.HT = 6
	for _, hp in { 6, 5, 4, 3, 2, 1 } do
		sc.HP = hp
		spire:updateIdle()
		bline("spire", spire)
	end
	spire.visible = false
	frames("spire", g, spire, 1)
	skip()
	spire.visible = true
	frames("spire", g, spire, 1)
	spire:die()
	skip()
	spire:turnTo(64, 60)
	bline("spire", spire)
end

local function sequences()
	sceneUp = true
	emittersGroup = make(J.Group)
	effectsGroup = make(J.Group)
	seen = 0
	g = make(J.Group)
	for i = 0, level:length() - 1 do
		level.heroFOV[i] = true
	end

	simple()
	melee()
	zappers()
	emitting()
	summoners()
	bosses()
	floating()

	sceneUp = false
	walls()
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
	-- the view classes, as the oracle's stubs and scene
	makeParticles()
	for name, fake in fakes do
		rawset(J, name, fake)
	end

	-- a game with no scene up, as the oracle's
	Game.instance = {}
	Camera.main = make(Camera, 0, 0, 480, 320, 2)

	local Terrain = J.Terrain
	level = make(J.SewerLevel)
	level:setSize(12, 10)
	for i = 0, level:length() - 1 do
		level.map[i] = Terrain.EMPTY
	end
	level._rooms = make(J.ArrayList)
	Dungeon.level = level
	Dungeon.depth = 1

	hero = make(J.Hero)
	hero.pos = 40
	Dungeon.hero = hero

	J.GLog.update:add(function(text: string): boolean
		fx("GLog " .. text)
		return false
	end)

	local Random = J.Random
	Random.pushGenerator(1234)
	sprites()
	p(`R sprites {Random.Int()}`)
	variants()
	p(`R variants {Random.Int()}`)
	Random.popGenerator()

	Random.pushGenerator(5678)
	sequences()
	p(`R sequences {Random.Int()}`)
	Random.popGenerator()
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
		if want[i] ~= have[i] then
			table.insert(diffs, `line {i}:\n  want {want[i] or "<none>"}\n  have {have[i] or "<none>"}`)
			if #diffs >= 6 then
				break
			end
		end
	end
	check(#diffs == 0, `{#want} lines, differences:\n` .. table.concat(diffs, "\n"))
end

local tests = {}

tests["every sprite as constructed: texture, film, animations, shadow, blood, scale, bolt type"] = function()
	compare({ "S", "A", "K" })
end

tests["the variants: ward tiers, DM-300 enraged, vault elemental forms, prismatic tint, ghoul"] = function()
	compare({ "T" })
end

tests["scripted sequences: frames and callbacks in the original's order and timing"] = function()
	compare({ "B", "E" })
end

tests["the view calls: bolts, rays, lightning, splashes, sounds, log lines"] = function()
	compare({ "F" })
end

tests["the emitters each sprite takes, and the fields a sequence checks"] = function()
	compare({ "X", "V" })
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
