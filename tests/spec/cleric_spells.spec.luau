-- The Cleric's spells against the original: every line of tests/fixtures/cleric_spells.txt, printed
-- by tools/oracle/ClericSpellsOracle.java from the original compiled headless
-- (bash tools/oracle/run-cleric-spells.sh), is rebuilt here from the same calls on the port.
--
--   A        every spell for each subclass with every spell talent at 1-3 points: name, short and
--            full descriptions, icon, targeting flags, charge use, castable
--   L        ClericSpell.getSpellList per tier for five heroes
--   B        charge use and castability (the spell's and the tome's) under the spells' own conditions
--   C*       73 casts on a test level under two seeds each: the hero, the tome (level, charge,
--            partial charge, exp), the chars, new mobs, the held ally, the level, the log and the
--            next int, and an ascended hero's AscendBuff (every spell but the three forms, the
--            paladin's extension, Satiated Spells, the spells of an ally held by Stasis and of one
--            empowered by Power of Many, the ascended form's spells and counters)
--   T*       HolyWepBuff/HolyArmBuff extension and texts, every buff's icon and fade, the trackers'
--            saves, BodyFormBuff and SpiritFormBuff with their effects, Illuminated's text, Smite's
--            bonus damage, DivineShield with no ascended hero and with one, the light wall and
--            hallowed terrain
--
-- What the oracle cannot reach headless, and how it is handled (see its header): there is no
-- scene. Every sprite is the oracle's RecSprite (AbilitiesOracle's): it draws nothing and logs zap,
-- operate and erase; a sprite attack's callback, a MagicMissile's and a MissileSprite's are kept and
-- run first made first, as the animations would end. CellEmitter is the oracle's quiet stub, and
-- AttackIndicator.target logs the target and hands it to QuickSlotButton (the indicator's image needs
-- textures). The cases that put a held ally back run with a GameScene made without create() whose fog
-- and wall map update nothing. The armor abilities come in as their buffs: an ascended hero has a
-- reset AscendedForm.AscendBuff, an empowered ally PowerOfMany.PowerBuff.
--
-- Left out on purpose, and why:
-- - BodyForm, MindForm and SpiritForm cast by showing Trinity's WndItemtypeSelect, which needs
--   fonts headless: their texts, costs and castability are compared (A, B) and their buffs with
--   every kind of effect (TB, TP), their casts are not.
-- - RecallInscription of a scroll: Scroll.readAnimation casts the hero's sprite to HeroSprite, which
--   the oracle's sprite is not; a runestone is recalled instead.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local noScene = require("../lib/no_scene")
noScene.quietCellEmitter(J)
noScene.cellSelector(J)
local Class = J.Class
local Jm = J.Jm

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- Messages' static initializer asks SPDSettings for the language
do
	local before = rawget(J, "SPDSettings")
	rawset(J, "SPDSettings", {
		language = function()
			return J.Languages.ENGLISH
		end,
	})
	local _ = J.Messages
	rawset(J, "SPDSettings", before)
end

-- ---------- the fixture ----------

local rows: { [string]: { { string } } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/cleric_spells.txt"), "[^\r\n]+") do
	local w = string.split(line, "\t")
	rows[w[1]] = rows[w[1]] or {}
	table.insert(rows[w[1]], w)
end

local function want(tag: string): { { string } }
	local r = rows[tag]
	check(r ~= nil and #r > 0, "no " .. tag .. " lines in the fixture")
	return r
end

-- Java's "" + v, escaped as the oracle escapes it
local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	end
	local s = tostring(v)
	return (string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"), "\t", "\\t"))
end

local function simple(o: any): string
	if o == nil then
		return "null"
	end
	local c = if rawget(o, "__fullName") ~= nil then o else Class.of(o)
	return (string.match(c.__fullName, "([^%.%$]+)$"))
end

local function sameCol(what: string, got: string, wanted: string)
	if got ~= wanted then
		error(`{what}:\n  port     {got}\n  original {wanted}`, 2)
	end
end

-- compares the port's values with a fixture row from column `from`
local function same(what: string, row: { string }, from: number, got: { any })
	for i = 1, select("#", table.unpack(got)) do
		sameCol(`{what}: column {from + i - 1}`, str(got[i]), row[from + i - 1])
	end
end

local Dungeon = J.Dungeon
local Random = J.Random
local Actor = J.Actor
local Buff = J.Buff

local LOG = {}
local function log(s: string)
	table.insert(LOG, s)
end

J.GLog.update:add(function(text: string): boolean
	log("glog " .. text)
	return false
end)
J.Notes.reset()
J.Badges.loadGlobal()
Dungeon.challenges = 0
Dungeon.depth = 3
Dungeon.branch = 0
-- the oracle's TargetHealthIndicator.instance, Game.instance and Camera.main
J.TargetHealthIndicator.instance = setmetatable({}, J.TargetHealthIndicator)
if J.Game.instance == nil then
	J.Game.instance = setmetatable({}, J.Game)
end
J.Camera.main = Class.make(J.Camera, 0, 0, 100, 100, 1)

-- ---------- the view ----------

local VIEW = J.view("NotAViewClass")

-- what a sprite's parent was handed, in order: missiles' callbacks and delayers
local PENDING: { any } = {}

-- the oracle's FakeMissileSprite: keeps its callback (HolyLance's lance)
local function fakeMissileSprite(): any
	return {
		reset = function(_: any, _from: any, _to: any, _item: any, cb: any)
			log("lance" .. (if cb == nil then "" else " cb"))
			if cb ~= nil then
				table.insert(PENDING, cb)
			end
		end,
	}
end

local function fakeMissile(): any
	return {
		reset = function(_: any, type: number, _from: any, _to: any, cb: any)
			log(`missile {type}` .. (if cb == nil then "" else " cb"))
			if cb ~= nil then
				table.insert(PENDING, cb)
			end
		end,
	}
end

-- the oracle's CaptureGroup
local PARENT: any = setmetatable({
	recycle = function(_: any, cls: any): any
		if cls == J.MagicMissile or Class.isA(cls, J.MagicMissile) then
			return fakeMissile()
		end
		if cls == J.MissileSprite then
			return fakeMissileSprite()
		end
		return Class.make(cls)
	end,
	add = function(_: any, g: any): any
		if Class.isA(g, J.Delayer) then
			log("delayer")
			table.insert(PENDING, g)
		end
		return g
	end,
}, {
	__index = function(_, _k)
		return function()
			return VIEW
		end
	end,
})

-- the oracle's RecSprite
local function fakeSprite(ch: any, visible: boolean): any
	local s: any = { parent = PARENT, visible = visible, ch = ch }
	local function none(): any
		return VIEW
	end
	for _, m in
		{
			"showStatus",
			"showStatusWithIcon",
			"flash",
			"burst",
			"die",
			"place",
			"idle",
			"move",
			"turnTo",
			"interruptMotion",
			"showAlert",
			"hideAlert",
			"showLost",
			"hideLost",
			"showInvestigate",
			"hideInvestigate",
			"add",
			"remove",
			"aura",
			"clearAura",
			"bloodBurstA",
			"attack",
			"emitter",
			"centerEmitter",
			"bottomEmitter",
			"spriteBurst",
			"kill",
			"destroy",
			"resetColor",
			"hardlight",
			"tint",
			"processStateRemoval",
			"link",
			"updateArmor",
		}
	do
		s[m] = none
	end
	s.looping = function(): boolean
		return false
	end
	-- alpha(a) draws nothing; alpha() reads Visual's, which nothing here changed
	s.alpha = function(_: any, a: number?): any
		return if a == nil then 1 else VIEW
	end
	s.center = function(): any
		return Class.make(J.PointF)
	end
	s.destinationCenter = s.center
	s.zap = function(_: any, cell: number)
		log(`zap {cell}`)
	end
	s.operate = function(_: any, cell: number)
		log(`operate {cell}`)
	end
	s.jump = function(_: any, from: number, to: number, callback: () -> ())
		log(`jump {from}>{to}`)
		callback()
	end
	s.killAndErase = function()
		log("erase")
	end
	-- an attack's callback is kept and run as the animation ending would
	s.attack = function(_: any, cell: number, cb: any?)
		if cb ~= nil then
			log(`attack {cell}`)
			table.insert(PENDING, cb)
		end
	end
	return s
end

local function itemSprite(): any
	return {
		drop = function(_: any, from: number?)
			if from == nil then
				log("sprite drop")
			else
				log("sprite drop " .. from)
			end
		end,
	}
end

-- ---------- the test level ----------

local M = want("M")[1]
local W, H = tonumber(M[2]) :: number, tonumber(M[3]) :: number
local MAP = {}
for t in string.gmatch(M[4], "[^,]+") do
	table.insert(MAP, tonumber(t) :: number)
end

local function cell(x: number, y: number): number
	return x + y * W
end

local function xy(s: string): number
	if s == "null" then
		return -1
	end
	local p = string.split(s, ",")
	return cell(tonumber(p[1]) :: number, tonumber(p[2]) :: number)
end

local HERO_POS = cell(2, 4)

-- the oracle's makeLevel(): every cell seen and visited; kills and badges count from nothing
local function makeLevel(): any
	J.Statistics.reset()
	J.Badges.reset()
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv.customTiles = Class.make(J.ArrayList)
	lv.customTerrain = Class.make(J.ArrayList)
	lv.customWalls = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i, t in MAP do
		lv.map[i - 1] = t
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	local room = Class.make(J.EmptyRoom)
	room:set(0, 0, W - 1, H - 1)
	lv._rooms = Class.make(J.ArrayList)
	lv._rooms:add(room)
	for i = 0, lv:length() - 1 do
		lv.heroFOV[i] = true
		lv.visited[i] = true
	end
	lv.drop = function(_: any, item: any, at: number): any
		log(`drop {simple(item)}x{item:quantity()} {at}`)
		local heap = Class.make(J.Heap)
		heap.sprite = itemSprite()
		return heap
	end
	Dungeon.level = lv
	return lv
end

local function heroOnLevel(cls: string, talents: string, pos: number): any
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass[cls]
	Dungeon.hero = h
	h.talents:clear()
	local tier = Class.make(J.LinkedHashMap)
	if talents ~= "-" then
		for _, t in string.split(talents, ",") do
			local p = string.split(t, "=")
			tier:put(J.Talent[p[1]], tonumber(p[2]) :: number)
		end
	end
	h.talents:add(tier)
	h.pos = pos
	h.sprite = fakeSprite(h, false)
	h.fieldOfView = J.JArray.new(Dungeon.level:length(), true)
	Actor.add(h)
	J.Item.curUser = h
	return h
end

-- the oracle's mob specs "pos:HP:HT:flags" (E rat, A ally, N snake, B Goo, T TransmogRat of a snake,
-- W ward, U wraith (undead), H hunting)
local function placeMobs(specs: string): { any }
	local out = {}
	if specs == "-" then
		return out
	end
	for _, spec in string.split(specs, ",") do
		local p = string.split(spec, ":")
		local f = p[4]
		local function has(c: string): boolean
			return string.find(f, c, 1, true) ~= nil
		end
		local m
		if has("W") then
			m = Class.make(J.WandOfWarding.Ward)
		elseif has("N") then
			m = Class.make(J.Snake)
		elseif has("B") then
			m = Class.make(J.Goo)
		elseif has("U") then
			m = Class.make(J.Wraith)
		elseif has("T") then
			local s = Class.make(J.Snake)
			s.pos = tonumber(p[1]) :: number
			m = Class.make(J.Ratmogrify.TransmogRat)
			m:setup(s)
		else
			m = Class.make(J.Rat)
		end
		m.pos = tonumber(p[1]) :: number
		m.HT = tonumber(p[3]) :: number
		m.HP = tonumber(p[2]) :: number
		if has("A") then
			m.alignment = J.Char.Alignment.ALLY
		end
		if has("H") then
			m.state = m.HUNTING
		end
		m.sprite = fakeSprite(m, true)
		Dungeon.level.mobs:add(m)
		Actor.add(m)
		table.insert(out, m)
	end
	return out
end

local function buffsOf(ch: any): string
	local s = {}
	for _, b in ch:buffs() do
		local t = simple(b) .. ":" .. Jm.fstr(b:cooldown())
		if Class.isA(b, J.ShieldBuff) then
			t ..= ":s" .. tostring(b:shielding())
		end
		table.insert(s, t)
	end
	return if #s == 0 then "-" else table.concat(s, ";")
end

local function charLine(ch: any): string
	return `{simple(ch)}@{ch.pos}:{ch.HP}/{ch.HT}:{ch:isAlive()}:{ch.alignment:name()}:{Jm.fstr(ch:cooldown())}:{buffsOf(
		ch
	)}`
end

local function levelState(): string
	local lv = Dungeon.level
	local diff = {}
	for i, t in MAP do
		if lv.map[i - 1] ~= t then
			table.insert(diff, `{i - 1}={lv.map[i - 1]}`)
		end
	end
	local s = table.concat(diff, ",") .. " blobs"
	local blobs = {}
	for _, b in lv.blobs do
		table.insert(blobs, b)
	end
	table.sort(blobs, function(a, b)
		return simple(a) < simple(b)
	end)
	for _, b in blobs do
		s ..= ` {simple(b)}:{b.volume}:`
		for i = 0, b.cur.length - 1 do
			if b.cur[i] > 0 then
				s ..= `{i}={b.cur[i]},`
			end
		end
	end
	s ..= " plants"
	for i = 0, lv:length() - 1 do
		local p = lv.plants:get(i)
		if p ~= nil then
			s ..= ` {i}={simple(p)}`
		end
	end
	s ..= " mapped"
	for i = 0, lv:length() - 1 do
		if lv.mapped[i] then
			s ..= ` {i}`
		end
	end
	return s
end

local function inActors(a: any): boolean
	for _, x in Actor.all() do
		if x == a then
			return true
		end
	end
	return false
end

-- mobs on the level that were not placed (Java's Collections.sort of the lines: by UTF-16 units)
local function extra(chars: { any }): string
	local out = {}
	for _, m in Dungeon.level.mobs do
		if not table.find(chars, m) then
			table.insert(out, `{charLine(m)}:{inActors(m)}`)
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

local function runPushes(): string
	local pushes = {}
	for _, a in Actor.all() do
		if a.pushStandIn or Class.isA(a, J.Pushing) then
			table.insert(pushes, a)
		end
	end
	table.sort(pushes, function(a, b)
		return a.ch:id() < b.ch:id()
	end)
	local s = {}
	for _, p in pushes do
		table.insert(s, `{simple(p.ch)}@{p.from}>{p.to}`)
		Actor.remove(p)
		if p.callback ~= nil then
			p.callback()
		end
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

-- the oracle's drive(): missiles' callbacks and delayers first made first, then the plain actors
local function drive()
	for _ = 1, 100 do
		if #PENDING > 0 then
			local o = table.remove(PENDING, 1)
			if type(o) == "function" then
				o()
			else
				o:onComplete()
			end
			continue
		end
		local plain = nil
		for _, a in Actor.all() do
			if
				not Class.isA(a, J.Char)
				and not (a.pushStandIn or Class.isA(a, J.Pushing))
				and not Class.isA(a, J.Blob)
				and not Class.isA(a, J.Buff)
				and (plain == nil or a:id() < plain:id())
			then
				plain = a
			end
		end
		if plain == nil then
			return
		end
		log("actor")
		plain:act()
	end
	error("drive never ended")
end

-- the oracle's AttackIndicator stub (tools/oracle/stubs-cleric): the target is logged and handed to
-- QuickSlotButton; updateState does nothing
local attackIndicatorBefore = { target = J.AttackIndicator.target, updateState = J.AttackIndicator.updateState }
J.AttackIndicator.target = function(target: any)
	if target == nil then
		return
	end
	log(`attack target {target.pos}`)
	J.QuickSlotButton.target(target)
end
J.AttackIndicator.updateState = function() end

-- the oracle's sceneWithFog(): a bare GameScene whose fog and wall map update nothing
local function sceneWithFog(): () -> ()
	local down = noScene.bareScene(J)
	local scene = J.GameScene.scene
	scene.fog = {
		updateFog = function(_: any, a: any?)
			if a == nil then
				log("fog")
			end
		end,
		updateFogArea = function() end,
	}
	scene.wallBlocking = { updateMap = function() end, updateArea = function() end }
	return down
end

local CLERIC_TALENTS = {
	"SATIATED_SPELLS",
	"HOLY_INTUITION",
	"SHIELD_OF_LIGHT",
	"RECALL_INSCRIPTION",
	"SUNRAY",
	"DIVINE_SENSE",
	"BLESS",
	"CLEANSE",
	"HOLY_LANCE",
	"HALLOWED_GROUND",
	"MNEMONIC_PRAYER",
	"LAY_ON_HANDS",
	"AURA_OF_PROTECTION",
	"WALL_OF_LIGHT",
	"DIVINE_INTERVENTION",
	"JUDGEMENT",
	"FLASH",
	"BODY_FORM",
	"MIND_FORM",
	"SPIRIT_FORM",
	"BEAMING_RAY",
	"LIFE_LINK",
	"STASIS",
}

local function allTalents(pts: number): string
	local s = {}
	for _, t in CLERIC_TALENTS do
		table.insert(s, t .. "=" .. pts)
	end
	return table.concat(s, ",")
end

local function tomeOf(h: any, charge: number): any
	local t = Class.make(J.HolyTome)
	t._charge = charge
	t.chargeCap = 10
	h.belongings._artifact = t
	return t
end

local function tomeLine(t: any): string
	return `{t:level()}:{t._charge}:{Jm.fstr(t.partialCharge)}:{t.exp}`
end

local function names(spells: any): string
	local s = {}
	for _, sp in spells do
		table.insert(s, simple(sp))
	end
	return if #s == 0 then "-" else table.concat(s, ",")
end

local function spell(name: string): any
	return J[name].INSTANCE
end

local ITEMS = "com.shatteredpixel.shatteredpixeldungeon.items."

-- an item class by the oracle's name under items ("scrolls.ScrollOfIdentify"), or nil while it is
-- not ported
local function itemClass(name: string): any
	local simpleName = string.match(name, "([^%.]+)$") :: string
	if not J.has(simpleName) then
		return nil
	end
	return Class.byName(ITEMS .. name)
end

local function condition(h: any, c: string)
	if c == "cool" then
		Buff.prolong(h, J.GuidingLight.GuidingLightPriestCooldown, 50)
	elseif c == "wall" then
		J.GameScene.add(J.Blob.seed(cell(5, 5), 20, J.WallOfLight.LightWall))
	elseif c == "lance" then
		Buff.affect(h, J.HolyLance.LanceCooldown, 30)
	elseif c == "stasis" then
		local r = Class.make(J.Rat)
		r.alignment = J.Char.Alignment.ALLY
		Buff.prolong(h, J.Stasis.StasisBuff, 60)
		h:buff(J.Stasis.StasisBuff).stasisAlly = r
	elseif string.sub(c, 1, 5) == "used=" then
		Buff.prolong(h, J.RecallInscription.UsedItemTracker, 10).item = itemClass(string.sub(c, 6))
	elseif string.sub(c, 1, 3) == "asc" or c == "dic" then
		local ab = Buff.affect(h, J.AscendedForm.AscendBuff)
		ab:reset()
		if c == "asc2" then
			ab.flashCasts = 2
		end
		if c == "dic" then
			ab.divineInverventionCast = true
		end
	elseif c == "pow" then
		-- the oracle's placeMobs and mobFlags of "3,5:20:20:AO"
		local ally = placeMobs(`{cell(3, 5)}:20:20:AO`)[1]
		Buff.affect(ally, J.PowerOfMany.PowerBuff, 100)
	end
end

local tests = {}

tests["A: every spell's texts, cost and castability"] = function()
	local aRows = want("A")
	local i = 0
	for _, sub in { "NONE", "PRIEST", "PALADIN" } do
		for pts = 1, 3 do
			Actor.clear()
			makeLevel()
			local h = heroOnLevel("CLERIC", allTalents(pts), HERO_POS)
			h.subClass = J.HeroSubClass[sub]
			h.lvl = 7
			for _, s in J.ClericSpell.getAllSpells() do
				i += 1
				local r = aRows[i]
				same(`A {sub} {pts} {simple(s)}`, r, 2, {
					sub,
					pts,
					simple(s),
					s:name(),
					s:shortDesc(),
					s:desc(),
					s:icon(),
					s:targetingFlags(),
					s:usesTargeting(),
					Jm.fstr(s:chargeUse(h)),
					s:canCast(h),
				})
			end
		end
	end
	check(i == #aRows, `A: {i} spells, {#rows} lines`)
	Actor.clear()
	Dungeon.hero = nil
end

tests["AJ: Judgement's text for an ascended hero after spell casts"] = function()
	local ajRows = want("AJ")
	check(#ajRows == 18, `AJ: {#ajRows} lines`)
	for _, r in ajRows do
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", `JUDGEMENT={r[2]}`, HERO_POS)
		J.Buff.affect(h, J.AscendedForm.AscendBuff):reset()
		h:buff(J.AscendedForm.AscendBuff).spellCasts = tonumber(r[3]) :: number
		same(`AJ {r[2]} {r[3]}`, r, 4, { spell("Judgement"):desc() })
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["L: the spell lists per tier"] = function()
	for _, r in want("L") do
		local p = string.split(r[2], " ")
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", p[2], HERO_POS)
		h.subClass = J.HeroSubClass[p[1]]
		local s = {}
		for tier = 1, J.Talent.MAX_TALENT_TIERS do
			table.insert(s, names(J.ClericSpell.getSpellList(h, tier)))
		end
		sameCol("L " .. r[2], table.concat(s, " "), r[3])
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["B: costs and castability under the spells' own conditions"] = function()
	for _, r in want("B") do
		local p = string.split(r[2], " ")
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", p[2], HERO_POS)
		h.subClass = J.HeroSubClass[p[3]]
		condition(h, p[4])
		local s = spell(p[1])
		local t = tomeOf(h, 10)
		same("B " .. r[2], r, 3, { Jm.fstr(s:chargeUse(h)), s:canCast(h), t:canCast(h, s), s:shortDesc() })
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function mobSpecs(s: string): string
	if s == "-" then
		return "-"
	end
	local out = {}
	for _, m in string.split(s, "/") do
		local at = string.find(m, ":", 1, true) :: number
		table.insert(out, `{xy(string.sub(m, 1, at - 1))}:{string.sub(m, at + 1)}`)
	end
	return table.concat(out, ",")
end

-- the oracle's castOptions()
local function castOptions(h: any, opts: string, chars: { any })
	if opts == "-" then
		return
	end
	for _, o in string.split(opts, ",") do
		if string.sub(o, 1, 4) == "lvl=" then
			h.lvl = tonumber(string.sub(o, 5)) :: number
		elseif o == "cool" then
			Buff.prolong(h, J.GuidingLight.GuidingLightPriestCooldown, 50)
		elseif o == "holywep" then
			Buff.affect(h, J.HolyWeapon.HolyWepBuff, 30)
		elseif o == "holyarm" then
			Buff.affect(h, J.HolyWard.HolyArmBuff, 30)
		elseif o == "sat" then
			Buff.affect(h, J.Talent.SatiatedSpellsTracker)
		elseif o == "wall" then
			condition(h, "wall")
		elseif o == "stasis" then
			local r = Class.make(J.Rat)
			r.alignment = J.Char.Alignment.ALLY
			r.HP = 7
			Buff.affect(r, J.Bless, 5)
			Buff.prolong(h, J.Stasis.StasisBuff, 60)
			h:buff(J.Stasis.StasisBuff).stasisAlly = r
		elseif o == "imm" then
			-- the held ally made immovable
			J.Stasis.getStasisAlly()._properties:add(J.Char.Property.IMMOVABLE)
		elseif string.sub(o, 1, 7) == "recall=" then
			Buff.prolong(h, J.RecallInscription.UsedItemTracker, 10).item = itemClass(string.sub(o, 8))
		elseif o == "sunblind" then
			for _, ch in chars do
				Buff.prolong(ch, J.Blindness, 2)
				Buff.prolong(ch, J.Sunray.SunRayRecentlyBlindedTracker, 2)
				Buff.affect(ch, J.Sunray.SunRayUsedTracker)
			end
		elseif o == "debuff" then
			Buff.affect(h, J.Poison):set(5)
			Buff.affect(h, J.Weakness, 5)
		elseif o == "buffs" then
			Buff.affect(h, J.Bless, 5)
			Buff.affect(h, J.Haste, 3)
			Buff.affect(h, J.Barrier):setShield(6)
		elseif string.sub(o, 1, 3) == "vd=" then
			Dungeon.level.viewDistance = tonumber(string.sub(o, 4)) :: number
		elseif o == "asc" then
			Buff.affect(h, J.AscendedForm.AscendBuff):reset()
		elseif string.sub(o, 1, 6) == "casts=" then
			h:buff(J.AscendedForm.AscendBuff).spellCasts = tonumber(string.sub(o, 7)) :: number
		elseif string.sub(o, 1, 6) == "flash=" then
			h:buff(J.AscendedForm.AscendBuff).flashCasts = tonumber(string.sub(o, 7)) :: number
		end
	end
end

local function mobFlags(chars: { any }, specs: string)
	if specs == "-" then
		return
	end
	for i, spec in string.split(specs, ",") do
		local f = string.split(spec, ":")[4]
		local ch = chars[i]
		if string.find(f, "I", 1, true) then
			Buff.affect(ch, J.GuidingLight.Illuminated)
		end
		if string.find(f, "P", 1, true) then
			Buff.affect(ch, J.Poison):set(4)
		end
		if string.find(f, "R", 1, true) then
			Buff.affect(ch, J.Cripple, 3)
		end
		if string.find(f, "O", 1, true) then
			Buff.affect(ch, J.PowerOfMany.PowerBuff, 100)
		end
		if string.find(f, "L", 1, true) then
			Buff.affect(ch, J.LifeLinkSpell.LifeLinkSpellBuff, 10)
		end
	end
end

-- the fixture's lines of one tag by case and seed
local function bySeed(tag: string): { [string]: { { string } } }
	local out = {}
	for _, r in want(tag) do
		local key = r[2] .. " " .. r[3]
		out[key] = out[key] or {}
		table.insert(out[key], r)
	end
	return out
end

tests["C: casts on a test level under seeds"] = function()
	local ch_, cc, cl, ca = bySeed("CH"), bySeed("CC"), bySeed("CL"), bySeed("CA")
	for _, c in want("C") do
		local id, seed = tonumber(c[2]) :: number, tonumber(c[3]) :: number
		local p = string.split(c[4], " ")
		local key = c[2] .. " " .. c[3]
		local what = `case {id} ({c[4]}) seed {seed}`
		Actor.clear()
		table.clear(LOG)
		table.clear(PENDING)
		makeLevel()
		local down = if string.find(p[7], "scene", 1, true) then sceneWithFog() else nil
		local h = heroOnLevel("CLERIC", p[3], xy(p[4]))
		h.subClass = J.HeroSubClass[p[2]]
		local mobs = mobSpecs(p[6])
		sameCol(what .. ": mobs", mobs, c[5])
		local chars = placeMobs(mobs)
		mobFlags(chars, mobs)
		castOptions(h, p[7], chars)
		local tome = tomeOf(h, 10)
		local s = spell(p[1])
		Random.pushGenerator(seed * 7777 + id)
		J.Generator.fullReset()
		local ok, err = pcall(function()
			if p[5] == "cast" then
				s:onCast(tome, h)
			elseif p[5] == "item" then
				local d = Class.make(J.Dagger)
				d.cursed = string.find(p[7], "item=c", 1, true) ~= nil
				s:onItemSelected(tome, h, d)
				log(`item {d.cursedKnown} {d.cursed}`)
			else
				local t = xy(p[5])
				s:onTargetSelected(tome, h, if t < 0 then nil else t)
			end
			drive()
		end)
		local exc = if ok then "-" else tostring(err)
		local pushes = runPushes()
		local hr = ch_[key][1]
		sameCol(what .. ": threw", tostring(exc ~= "-"), tostring(hr[8] ~= "-"))
		if exc ~= "-" then
			error(what .. ": " .. exc)
		end
		sameCol(what .. ": the hero", charLine(h), hr[4])
		same(what, hr, 5, { h.pos, h._ready, tomeLine(tome) })
		sameCol(what .. ": pushes", pushes, hr[9])
		for i, ch in chars do
			sameCol(what .. ": char " .. i, charLine(ch), cc[key][i][4])
		end
		local l = cl[key][1]
		sameCol(what .. ": the level", levelState(), l[4])
		sameCol(what .. ": new mobs", extra(chars), l[5])
		local held = J.Stasis.getStasisAlly()
		sameCol(what .. ": the held ally", if held == nil then "-" else charLine(held), l[6])
		sameCol(what .. ": the log", table.concat(LOG, "|"), l[7])
		sameCol(what .. ": next int", tostring(Random.Int()), l[8])
		local ab = h:buff(J.AscendedForm.AscendBuff)
		local a = ca[key]
		sameCol(what .. ": ascended", tostring(ab ~= nil), tostring(a ~= nil))
		if ab ~= nil then
			same(what .. ": AscendBuff", a[1], 4, { ab.left, ab.spellCasts, ab.flashCasts, ab.divineInverventionCast })
		end
		Random.popGenerator()
		if down then
			down()
		end
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function bundled(obj: any, into: any): any
	local b = Class.make(J.Bundle)
	obj:storeInBundle(b)
	into:restoreFromBundle(b)
	return into
end

local function fade(b: any): string
	return `{b:icon()}:{Jm.fstr(b:iconFadePercent())}`
end

tests["TW: HolyWepBuff and HolyArmBuff extended"] = function()
	local twRows = want("TW")
	local i = 0
	for _, sub in { "NONE", "PALADIN" } do
		for _, left in { 10, 50, 80 } do
			for _, ext in { 10, 20, 40 } do
				i += 1
				Actor.clear()
				makeLevel()
				local h = heroOnLevel("CLERIC", "-", HERO_POS)
				h.subClass = J.HeroSubClass[sub]
				local w = Buff.affect(h, J.HolyWeapon.HolyWepBuff, left)
				local a = Buff.affect(h, J.HolyWard.HolyArmBuff, left)
				local before = fade(w) .. "," .. fade(a)
				w:extend(ext)
				a:extend(ext)
				same(`TW {sub} {left} {ext}`, twRows[i], 2, {
					sub,
					Jm.fstr(left),
					Jm.fstr(ext),
					before,
					Jm.fstr(w:cooldown()),
					Jm.fstr(a:cooldown()),
					fade(w),
					fade(a),
					w:desc(),
					a:desc(),
				})
			end
		end
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TF: every buff's icon and fade"] = function()
	for _, r in want("TF") do
		local pts = tonumber(r[2]) :: number
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", allTalents(pts), HERO_POS)
		local bs = {
			Buff.affect(h, J.GuidingLight.GuidingLightPriestCooldown, 20),
			Buff.affect(h, J.ShieldOfLight.ShieldOfLightTracker, 3),
			Buff.affect(h, J.RecallInscription.UsedItemTracker, 7),
			Buff.affect(h, J.DivineSense.DivineSenseTracker, 30),
			Buff.affect(h, J.AuraOfProtection.AuraBuff, 12),
			Buff.affect(h, J.HolyLance.LanceCooldown, 9),
			Buff.affect(h, J.BodyForm.BodyFormBuff, 6),
			Buff.affect(h, J.SpiritForm.SpiritFormBuff, 11),
			Buff.affect(h, J.BeamingRay.BeamingRayBoost, 4),
			Buff.affect(h, J.LifeLinkSpell.LifeLinkSpellBuff, 5),
			Buff.affect(h, J.Stasis.StasisBuff, 33),
			Buff.affect(h, J.Smite.SmiteTracker, 1),
			Buff.affect(h, J.Sunray.SunRayRecentlyBlindedTracker, 2),
		}
		local s = {}
		for _, b in bs do
			table.insert(s, `{simple(b)}:{fade(b)}:{b.type:name()}`)
		end
		sameCol("TF " .. pts, table.concat(s, ","), r[3])
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TS, TU: the trackers' saves and Recall Inscription's texts"] = function()
	local r = want("TS")[1]
	local t = Class.make(J.ShieldOfLight.ShieldOfLightTracker)
	t.object = 17
	local bt = Class.make(J.BeamingRay.BeamingRayBoost)
	bt.object = 23
	same("TS", r, 2, {
		bundled(t, Class.make(J.ShieldOfLight.ShieldOfLightTracker)).object,
		bundled(bt, Class.make(J.BeamingRay.BeamingRayBoost)).object,
	})
	for _, u in want("TU") do
		local pts = tonumber(u[3]) :: number
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", "RECALL_INSCRIPTION=" .. pts, HERO_POS)
		condition(h, "used=" .. u[2])
		local tr = h:buff(J.RecallInscription.UsedItemTracker)
		local back = bundled(tr, Class.make(J.RecallInscription.UsedItemTracker))
		same(
			"TU " .. u[2] .. " " .. pts,
			u,
			4,
			{ tr:desc(), fade(tr), simple(back.item), J.RecallInscription.INSTANCE:desc() }
		)
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function effectOf(name: string): any
	return Class.make(Class.byName(ITEMS .. name) :: any)
end

tests["TB, TP: the forms' buffs and their effects"] = function()
	for _, r in want("TB") do
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", "BODY_FORM=2", HERO_POS)
		local t = Buff.affect(h, J.BodyForm.BodyFormBuff, 8)
		if r[2] ~= "-" then
			t:setEffect(effectOf(r[2]))
		end
		local back = bundled(t, Class.make(J.BodyForm.BodyFormBuff))
		same("TB " .. r[2], r, 3, {
			simple(t:enchant()),
			simple(t:glyph()),
			t:desc(),
			fade(t),
			simple(back:enchant()),
			simple(back:glyph()),
			J.BodyForm.duration(),
		})
	end
	for _, r in want("TP") do
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", "SPIRIT_FORM=3", HERO_POS)
		local ht = `{h.HP}/{h.HT}`
		local t = Buff.affect(h, J.SpiritForm.SpiritFormBuff, 20)
		if r[2] ~= "-" then
			t:setEffect(effectOf(r[2]))
		end
		local mid = `{h.HP}/{h.HT}`
		local ring = if t:ring() == nil then "null" else `{simple(t:ring())}:{t:ring():level()}`
		local art = if t:artifact() == nil then "null" else `{simple(t:artifact())}:{t:artifact():visiblyUpgraded()}`
		local desc = t:desc()
		t:detach()
		same("TP " .. r[2], r, 3, {
			ht,
			mid,
			ring,
			art,
			desc,
			`{h.HP}/{h.HT}`,
			J.SpiritForm.ringLevel(),
			J.SpiritForm.artifactLevel(),
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TI, TM, TD, TE: Illuminated, Smite's damage, DivineShield"] = function()
	for _, r in want("TI") do
		local p = string.split(r[2], " ")
		Actor.clear()
		makeLevel()
		local h = heroOnLevel(p[1], "-", HERO_POS)
		h.subClass = J.HeroSubClass[p[2]]
		local il = Class.make(J.GuidingLight.Illuminated)
		same("TI " .. r[2], r, 3, {
			il:desc(),
			il:icon(),
			il.type:name(),
			J.GuidingLight.INSTANCE:desc(),
			J.HolyWeapon.INSTANCE:desc(),
		})
	end
	for _, r in want("TM") do
		local lvl, m = tonumber(r[2]) :: number, r[3]
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", "-", HERO_POS)
		h.lvl = lvl
		local mob = placeMobs(`{cell(4, 4)}:20:20:{m}`)[1]
		Random.pushGenerator(31 * lvl + #m)
		local s = {}
		for _ = 1, 5 do
			table.insert(s, tostring(J.Smite.bonusDmg(h, mob)))
		end
		same(`TM {lvl} {m}`, r, 4, { table.concat(s, ","), Random.Int() })
		Random.popGenerator()
	end
	do
		local r = want("TD")[1]
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		heroOnLevel("CLERIC", "-", HERO_POS)
		local ally = placeMobs(`{cell(3, 5)}:20:20:A`)[1]
		local d = Buff.affect(ally, J.DivineIntervention.DivineShield)
		d:setShield(60)
		local before = `{d:shielding()}:{d._shielding}`
		d:act()
		same("TD", r, 2, { before, d.target == nil, ally:buffs():size(), table.concat(LOG, "|") })
	end
	do
		local r = want("TE")[1]
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("CLERIC", "-", HERO_POS)
		local AscendBuff = J.AscendedForm.AscendBuff
		local ab = Buff.affect(h, AscendBuff)
		ab:reset()
		ab.left = 1
		local ally = placeMobs(`{cell(3, 5)}:20:20:A`)[1]
		local d = Buff.affect(ally, J.DivineIntervention.DivineShield)
		d:setShield(60)
		local before = `{d:shielding()}:{d._shielding}`
		d:act()
		local kept = `{d.target ~= nil}:{Jm.fstr(d:cooldown())}:{d:shielding()}`
		ab:act()
		same("TE", r, 2, {
			before,
			kept,
			h:buff(AscendBuff) == nil,
			d.target == nil,
			ally:buffs():size(),
			d:shielding(),
			table.concat(LOG, "|"),
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TL, TH: the light wall and hallowed terrain"] = function()
	do
		local r = want("TL")[1]
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		heroOnLevel("CLERIC", "-", HERO_POS)
		local Blob = J.Blob
		local LightWall = J.WallOfLight.LightWall
		local w = Blob.seed(cell(5, 5), 3, LightWall)
		J.GameScene.add(w)
		Blob.seed(cell(5, 6), 2, LightWall)
		local s = {}
		for _ = 1, 4 do
			table.insert(s, `{w.volume}:{Dungeon.level.solid[cell(5, 5)]}:{Dungeon.level.passable[cell(5, 6)]} `)
			w:act()
		end
		Blob.seed(cell(4, 5), 5, LightWall)
		table.insert(s, `{Dungeon.level.solid[cell(4, 5)]} `)
		w:fullyClear()
		table.insert(s, `{w.volume}:{Dungeon.level.solid[cell(4, 5)]}`)
		same("TL", r, 2, { table.concat(s), w:tileDesc(), w.alwaysVisible })
	end
	for _, r in want("TH") do
		local seed, pts = tonumber(r[2]) :: number, tonumber(r[3]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		local h = heroOnLevel("CLERIC", "HALLOWED_GROUND=" .. pts, HERO_POS)
		h.HP = 15
		local chars = placeMobs(`{cell(3, 4)}:10:20:A,{cell(2, 5)}:20:20:E,{cell(3, 3)}:20:20:A`)
		Random.pushGenerator(555 * seed + pts)
		local HallowedGround = J.HallowedGround
		for i = 0, Dungeon.level:length() - 1 do
			if Dungeon.level:distance(i, HERO_POS) <= 2 and not Dungeon.level.solid[i] then
				J.GameScene.add(J.Blob.seed(i, 6, HallowedGround.HallowedTerrain))
			end
		end
		if seed == 3 then
			Buff.count(h, HallowedGround.HallowedFurrowTracker, 99)
		end
		local b = Dungeon.level.blobs:get(HallowedGround.HallowedTerrain)
		for _ = 1, 10 do
			b:act()
		end
		local s = {}
		for _, ch in chars do
			table.insert(s, charLine(ch) .. ",")
		end
		same(`TH {seed} {pts}`, r, 4, {
			charLine(h),
			table.concat(s),
			levelState(),
			b:tileDesc(),
			table.concat(LOG, "|"),
			Random.Int(),
		})
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests.__cleanup = function()
	J.AttackIndicator.target = attackIndicatorBefore.target
	J.AttackIndicator.updateState = attackIndicatorBefore.updateState
end

return tests
