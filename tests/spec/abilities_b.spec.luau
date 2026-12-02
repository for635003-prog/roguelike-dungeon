-- The huntress's, duelist's and cleric's armor abilities against the original: every line of
-- tests/fixtures/abilities_b.txt, printed by tools/oracle/AbilitiesBOracle.java from the original
-- compiled headless (bash tools/oracle/run-abilities-b.sh), is rebuilt here from the same calls on
-- the port.
--
--   A        per ability: name, short and full descriptions, icon, talents, prompt, targeting, base
--            cost, chargeUse with 0-4 points of Heroic Energy
--   B        chargeUse and the prompt under the abilities' own modifiers (a spirit hawk up,
--            Elimination Match, a powered light ally or rat)
--   C*       80 activations on a test level under three seeds each: Spectral Blades (fan, projecting
--            through a wall, the furthest blades dropped), Nature's Power, Spirit Hawk (summoned,
--            no space, directed), Challenge (every refusal, Close the Gap's blink, spectators
--            frozen), Elemental Strike (no weapon, no enchantment, every enchantment and curse, and
--            twelve random cursed wand effects through Wondrous), Feint, Ascended Form, Power of Many
--            (every refusal, an ally powered, a light ally made and directed) and Trinity with no form
--   TH, THD  HawkAlly: sight and speed by talent, Swift Spirit's dodges, its rolls, Go for the Eyes,
--            its texts, time, save and end
--   TN       naturesPowerTracker's extensions
--   TC       a duel ended by a kill, by the target turning ally and by running out, with
--            Invigorating Victory and Elimination Match; DuelParticipant's texts and save
--   TF       AfterImage drawing attacks with Feigned Retreat, Expose Weakness and Counter Ability
--   TA       AscendBuff: shield, texts, turns and save
--   TP       LightAlly and PowerBuff
--   TT*      Trinity: charge cost per effect class, texts, targetedPos with a mind form, save, and
--            activate with no form
--   SE       SummonElemental's no-space warning, asked of SpiritHawk.class (the CL text of case 10)
--   TSA      AscendBuff's end taking every char's DivineShield with it
--   TSP      PowerBuff paused by BeamingRayBoost and LifeLinkSpellBuff
--   TSS      Power of Many while Stasis holds an ally
--
-- What the oracle cannot reach headless, and how it is handled (see its header): there is no scene.
-- Every sprite is the oracle's RecSprite: it draws nothing, logs zap, operate, attack, jump and
-- erase; HeroicLeap's jump lands at once, Feint's jump and an attack keep their callback, which runs
-- when the animation would end. A sprite's parent makes a MagicMissile or a MissileSprite that only
-- keeps its callback, and keeps a Delayer it is given; both sides run those callbacks, the delayers'
-- onComplete and the plain actors an ability added, one at a time, first made first. CellEmitter is
-- the oracle's stub. TargetHealthIndicator.instance (made without its constructor) and
-- AttackIndicator.instance (a new one) are made again for every case, and QuickSlotButton's and
-- InventoryPane's last targets cleared. Spirit Hawk, Feint and Power of Many's light ally run with a
-- GameScene made without create() and a fog and wall map that take updates and draw nothing.
--
-- Left out on purpose, and why:
-- - Trinity's windows (WndUseTrinity, WndItemtypeSelect, WndItemConfirm) need fonts headless; the
--   effects they apply are the cleric's spells' (BodyForm, MindForm, SpiritForm), compared in their
--   own spec.
-- - HawkAlly's and LightAlly's directed AI (DirectableAlly) is the mob package's, compared there.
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
for line in string.gmatch(fs.readFile("tests/fixtures/abilities_b.txt"), "[^\r\n]+") do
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

-- SOFT=1 in the environment prints every difference instead of stopping at the first
local SOFT = require("@lune/process").env.SOFT ~= nil

local function sameCol(what: string, got: string, wanted: string)
	if got ~= wanted then
		if SOFT then
			print(`DIFF {what}:\n  port     {got}\n  original {wanted}`)
			return
		end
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

-- the oracle's FakeMissileSprite: keeps the callback, draws nothing
local function fakeMissileSprite(): any
	return {
		reset = function(_: any, _from: any, to: any, _item: any, cb: any)
			local where = if type(to) == "number"
				then tostring(to)
				elseif Class.isA(to, J.PointF) then "point"
				else "visual"
			log(`missile sprite {where}` .. (if cb == nil then "" else " cb"))
			if cb ~= nil then
				table.insert(PENDING, cb)
			end
		end,
		hardlight = function() end,
		alpha = function() end,
	}
end

-- the oracle's CaptureGroup
local PARENT: any = setmetatable({
	recycle = function(_: any, cls: any): any
		if cls == J.MagicMissile or Class.isA(cls, J.MagicMissile) then
			return fakeMissile()
		end
		if cls == J.MissileSprite or Class.extends(cls, J.MissileSprite) then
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
	-- jump(from, to, callback) lands at once; Feint's jump(from, to, height, duration, callback)
	-- keeps its callback, which runs when the animation would end
	s.jump = function(_: any, from: number, to: number, a: any, _b: any, c: any)
		if type(a) == "function" then
			log(`jump {from}>{to}`)
			a()
		else
			log(`jump {from}>{to} later`)
			table.insert(PENDING, c)
		end
	end
	-- attack(cell) plays the animation; attack(cell, callback) keeps the callback
	s.attack = function(_: any, cell: number, cb: any)
		if cb ~= nil then
			log(`attack {cell}`)
			table.insert(PENDING, cb)
		end
	end
	s.killAndErase = function()
		log("erase")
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

local PKG = "com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities."

local function ability(name: string): any
	return Class.make(J.Item.classFor(PKG .. name))
end

local function talentNames(a: any): string
	local s = {}
	for _, t in a:talents() do
		table.insert(s, t:name())
	end
	return table.concat(s, ",")
end

-- the oracle's resetUi(): TargetHealthIndicator.instance made without its constructor, a new
-- AttackIndicator, QuickSlotButton's and InventoryPane's last targets cleared
local function resetUi()
	J.TargetHealthIndicator.instance = setmetatable({}, J.TargetHealthIndicator)
	J.QuickSlotButton.lastTarget = nil
	J.InventoryPane.lastTarget = nil
	J.AttackIndicator.instance = Class.make(J.AttackIndicator)
end

-- the oracle's scene(true): the bare scene with a fog and wall map that take updates and draw nothing
local function quietScene(): () -> ()
	local down = noScene.bareScene(J)
	local scene = J.GameScene.scene
	local function none() end
	scene.fog = { updateFog = none, updateFogArea = none }
	scene.wallBlocking = { updateMap = none, updateMapCell = none, updateArea = none }
	return down
end

local function bundled(obj: any, into: any): any
	local b = Class.make(J.Bundle)
	obj:storeInBundle(b)
	into:restoreFromBundle(b)
	return into
end

local tests = {}

tests["A: names, texts, icons, talents, prompts and costs"] = function()
	Actor.clear()
	makeLevel()
	for _, r in want("A") do
		local h = heroOnLevel("DUELIST", "-", HERO_POS)
		local a = ability(r[2])
		local costs = {}
		for he = 0, 4 do
			h.talents:get(0):put(J.Talent.HEROIC_ENERGY, he)
			table.insert(costs, Jm.fstr(a:chargeUse(h)))
		end
		same(r[2], r, 3, {
			a:name(),
			a:shortDesc(),
			a:desc(),
			a:icon(),
			talentNames(a),
			a:targetingPrompt(),
			a:useTargeting(),
			Jm.fstr(a.baseChargeUse),
			table.concat(costs, ","),
		})
		Actor.clear()
	end
	Dungeon.hero = nil
end

-- the oracle's hawk(): a spirit hawk with its own sprite
local function hawk(pos: number): any
	local hk = Class.make(J.SpiritHawk.HawkAlly)
	hk.pos = pos
	hk.sprite = fakeSprite(hk, true)
	Dungeon.level.mobs:add(hk)
	Actor.add(hk)
	return hk
end

-- the oracle's lightAlly(): a light ally of a level 5 hero, with a PowerBuff
local function lightAlly(pos: number): any
	local la = Class.make(J.PowerOfMany.LightAlly, 5)
	la.pos = pos
	la.sprite = fakeSprite(la, true)
	Dungeon.level.mobs:add(la)
	Actor.add(la)
	Buff.affect(la, J.PowerOfMany.PowerBuff, 100)
	return la
end

tests["B: chargeUse and prompts under the abilities' own modifiers"] = function()
	for _, r in want("B") do
		local p = string.split(r[2], " ")
		Actor.clear()
		makeLevel()
		Random.pushGenerator(4321)
		local h = heroOnLevel("DUELIST", p[2], HERO_POS)
		local function has(c: string): boolean
			return string.find(p[3], c, 1, true) ~= nil
		end
		if has("K") then
			hawk(cell(3, 4))
		end
		if has("E") then
			Buff.affect(h, J.Challenge.EliminationMatchTracker, 3)
		end
		if has("L") then
			lightAlly(cell(3, 4))
		end
		if has("P") then
			local r2 = placeMobs(`{cell(3, 4)}:20:20:A`)[1]
			Buff.affect(r2, J.PowerOfMany.PowerBuff, 100)
		end
		local a = ability(p[1])
		same(r[2], r, 3, { Jm.fstr(a:chargeUse(h)), a:targetingPrompt(), a:useTargeting() })
		Random.popGenerator()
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

-- the oracle's weapon(): an identified melee weapon of a level, with an enchantment or curse named
-- from items.weapon ("enchantments.Blazing", "curses.Annoying")
local function weaponOf(name: string, lvl: number, ench: string): any
	local w = Class.make(J[name])
	w:level(lvl)
	if ench ~= "-" then
		local cls = Class.byName("com.shatteredpixel.shatteredpixeldungeon.items.weapon." .. ench)
		w:enchant(Class.make(cls :: any))
	end
	w:identify()
	return w
end

local function options(h: any, opts: string)
	if opts == "-" then
		return
	end
	for _, o in string.split(opts, ";") do
		local function after(prefix: string): string?
			if string.sub(o, 1, #prefix) == prefix then
				return string.sub(o, #prefix + 1)
			end
			return nil
		end
		if o == "rooted" then
			h.rooted = true
		elseif o == "duel" then
			Buff.affect(h, J.Challenge.DuelParticipant)
		elseif o == "elim" then
			Buff.affect(h, J.Challenge.EliminationMatchTracker, 3)
		elseif after("lvl=") then
			h.lvl = tonumber(after("lvl=")) :: number
		elseif after("hp=") then
			h.HP = tonumber(after("hp=")) :: number
		elseif after("wep=") then
			local p = string.split(after("wep=") :: string, ":")
			h.belongings._weapon = weaponOf(p[1], tonumber(p[2]) :: number, p[3])
		elseif after("kinetic=") then
			Buff.affect(h, J.Kinetic.ConservedDamage):setBonus(tonumber(after("kinetic=")) :: number)
		elseif after("hawk=") then
			hawk(xy(after("hawk=") :: string))
		elseif after("light=") then
			lightAlly(xy(after("light=") :: string))
		elseif after("pow=") then
			local r = placeMobs(`{xy(after("pow=") :: string)}:20:20:A`)[1]
			Buff.affect(r, J.PowerOfMany.PowerBuff, 100)
		elseif after("dark=") then
			Dungeon.level.heroFOV[xy(after("dark=") :: string)] = false
		end
	end
end

-- the oracle's heroExtra(): Directed Power's boost, the furrow counter, conserved kinetic damage
local function heroExtra(h: any): string
	local ES = J.ElementalStrike
	local d = h:buff(ES.DirectedPowerTracker)
	local f = h:buff(ES.ElementalStrikeFurrowCounter)
	local k = h:buff(J.Kinetic.ConservedDamage)
	return (if d == nil then "-" else Jm.fstr(d.enchBoost))
		.. ":"
		.. (if f == nil then "-" else Jm.fstr(f:count()))
		.. ":"
		.. (if k == nil then "-" else tostring(k:damageBonus()))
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

-- Spectral Blades' fans: more than one blade, thrown over a HashSet<Char> (see the C test)
local IDENTITY_ORDERED: { [number]: boolean } = { [4] = true, [7] = true }

tests["C: activations on a test level under seeds"] = function()
	local ch_, cc, cl = bySeed("CH"), bySeed("CC"), bySeed("CL")
	for _, c in want("C") do
		local id, seed = tonumber(c[2]) :: number, tonumber(c[3]) :: number
		local p = string.split(c[4], " ")
		local key = c[2] .. " " .. c[3]
		local what = `case {id} ({c[4]}) seed {seed}`
		Actor.clear()
		table.clear(LOG)
		table.clear(PENDING)
		makeLevel()
		resetUi()
		local down = if string.find(p[7], "scene", 1, true) then quietScene() else nil
		Random.pushGenerator(seed * 7777 + id)
		J.Generator.fullReset()
		local h = heroOnLevel(p[2], p[3], xy(p[4]))
		local mobs = mobSpecs(p[6])
		sameCol(what .. ": mobs", mobs, c[5])
		local chars = placeMobs(mobs)
		options(h, p[7])
		local armor = Class.make(J.WarriorArmor)
		armor.charge = 100
		local a = ability(p[1])
		h.armorAbility = a
		local t = xy(p[5])
		local target = if t < 0 then nil else t
		local ok, err = pcall(function()
			a:activate(armor, h, target)
			drive()
		end)
		local exc = if ok then "-" else tostring(err)
		local pushes = runPushes()
		local hr = ch_[key][1]
		sameCol(what .. ": threw", tostring(exc ~= "-"), tostring(hr[8] ~= "-"))
		if exc ~= "-" then
			error(what .. ": " .. exc)
		end
		if IDENTITY_ORDERED[id] then
			-- the blades fly in the identity-hash order of a HashSet<Char>: the targets, the armor's
			-- charge and where everyone stands are compared, not who took which draw
			local function sorted(s: string): string
				local parts = string.split(s, "|")
				table.sort(parts)
				return table.concat(parts, "|")
			end
			local function standing(line: string): string
				local parts = string.split(line, ":")
				return `{parts[1]}:{parts[3]}:{parts[4]}`
			end
			sameCol(what .. ": the targets", sorted(table.concat(LOG, "|")), sorted(cl[key][1][6]))
			sameCol(what .. ": the hero", standing(charLine(h)), standing(hr[4]))
			same(what, hr, 5, { h.pos, Jm.fstr(armor.charge) })
			for i, ch in chars do
				sameCol(what .. ": char " .. i, standing(charLine(ch)), standing(cc[key][i][4]))
			end
			Random.popGenerator()
			continue
		end
		sameCol(what .. ": the hero", charLine(h), hr[4])
		same(what, hr, 5, { h.pos, Jm.fstr(armor.charge), heroExtra(h) })
		sameCol(what .. ": pushes", pushes, hr[9])
		for i, ch in chars do
			sameCol(what .. ": char " .. i, charLine(ch), cc[key][i][4])
		end
		local l = cl[key][1]
		sameCol(what .. ": the level", levelState(), l[4])
		sameCol(what .. ": new mobs", extra(chars), l[5])
		sameCol(what .. ": the log", table.concat(LOG, "|"), l[6])
		sameCol(what .. ": next int", tostring(Random.Int()), l[7])
		Random.popGenerator()
		if down then
			down()
		end
	end
	Actor.clear()
	Dungeon.hero = nil
end

local function charsLine(cs: { any }): string
	local s = {}
	for _, ch in cs do
		table.insert(s, charLine(ch))
	end
	return table.concat(s, ",")
end

tests["TH, THD: HawkAlly"] = function()
	for i, r in want("TH") do
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		resetUi()
		heroOnLevel("HUNTRESS", r[2], HERO_POS)
		Random.pushGenerator(600 + i - 1)
		local hk = hawk(cell(3, 4))
		local rat = placeMobs(`{cell(4, 4)}:20:20:E`)[1]
		local s = {
			`{hk.viewDistance},{Jm.fstr(hk.baseSpeed)},{hk.HP}/{hk.HT},{hk._defenseSkill},{hk:attackSkill(rat)} `,
		}
		for _ = 1, 9 do
			table.insert(s, `{hk:defenseSkill(rat)},`)
		end
		table.insert(s, " ")
		for _ = 1, 4 do
			table.insert(s, `{hk:damageRoll()},`)
		end
		table.insert(s, ` {hk:attackProc(rat, 7)} {charLine(rat)}`)
		local desc = hk:description()
		hk:spend(30.5)
		local left = `{Jm.fstr(hk.timeRemaining)}:{Jm.fstr(hk:cooldown())}`
		local back = bundled(hk, Class.make(J.SpiritHawk.HawkAlly))
		local saved = `{back.dodgesUsed}:{Jm.fstr(back.timeRemaining)}:{back.viewDistance}:{Jm.fstr(back.baseSpeed)}`
		hk.timeRemaining = 0
		local res = hk:act()
		same("TH " .. r[2], r, 3, {
			table.concat(s),
			desc,
			left,
			saved,
			`{res}:{charLine(hk)}:{inActors(hk)}:{Dungeon.level.mobs:contains(hk)}`,
			table.concat(LOG, "|"),
			Random.Int(),
		})
		Random.popGenerator()
	end
	Actor.clear()
	makeLevel()
	heroOnLevel("HUNTRESS", "SWIFT_SPIRIT=2", HERO_POS)
	same("THD", want("THD")[1], 2, { Class.make(J.SpiritHawk.HawkAlly):description() })
	Actor.clear()
	Dungeon.hero = nil
end

tests["TN: naturesPowerTracker"] = function()
	local Tracker = J.NaturesPower.naturesPowerTracker
	Actor.clear()
	makeLevel()
	local h = heroOnLevel("HUNTRESS", "-", HERO_POS)
	local t = Buff.prolong(h, Tracker, Tracker.DURATION)
	local s = { `{t:icon()}:{Jm.fstr(t:iconFadePercent())} ` }
	for _, turns in { 3, 0, -2, 2, 5 } do
		t:extend(turns)
		table.insert(s, `{Jm.fstr(t:cooldown())}:{t.extensionsLeft}:{Jm.fstr(t:iconFadePercent())},`)
	end
	same("TN", want("TN")[1], 2, { table.concat(s) })
	Actor.clear()
	Dungeon.hero = nil
end

tests["TC: duels and their ends"] = function()
	local DuelParticipant = J.Challenge.DuelParticipant
	local talents =
		{ "-", "INVIGORATING_VICTORY=1", "INVIGORATING_VICTORY=3,ELIMINATION_MATCH=2", "INVIGORATING_VICTORY=4" }
	local tcRows = want("TC")
	local n = 0
	for i, tal in talents do
		for _, how in { "K", "A", "L" } do
			n += 1
			local r = tcRows[n]
			Actor.clear()
			table.clear(LOG)
			table.clear(PENDING)
			makeLevel()
			resetUi()
			Random.pushGenerator(700 + (i - 1) * 10 + string.byte(how))
			J.Generator.fullReset()
			local h = heroOnLevel("DUELIST", tal, HERO_POS)
			h.HP = 10
			local cs = placeMobs(`{cell(5, 4)}:20:20:E,{cell(6, 6)}:20:20:E,{cell(3, 7)}:20:20:A`)
			local armor = Class.make(J.WarriorArmor)
			armor.charge = 100
			local a = Class.make(J.Challenge)
			h.armorAbility = a
			a:activate(armor, h, cs[1].pos)
			table.clear(PENDING)
			local hb = h:buff(DuelParticipant)
			local eb = cs[1]:buff(DuelParticipant)
			hb:addDamage(8)
			local texts = `{hb:icon()}:{hb:iconTextDisplay()}:{Jm.fstr(hb:iconFadePercent())}:{hb:desc()}`
			local start = charLine(h) .. "," .. charsLine(cs)
			if how == "K" then
				cs[1]:damage(100, h)
				eb:act()
				hb:act()
				eb:act()
			elseif how == "A" then
				cs[1].alignment = J.Char.Alignment.ALLY
				eb:act()
			else
				local t = 0
				while t < 11 and hb.target ~= nil do
					hb:act()
					t += 1
				end
			end
			local back = bundled(hb, Class.make(DuelParticipant))
			same(`TC {tal} {how}`, r, 2, {
				tal,
				how,
				texts,
				start,
				charLine(h) .. "," .. charsLine(cs),
				`{back.left}:{back.takenDmg}`,
				table.concat(LOG, "|"),
				Random.Int(),
			})
			Random.popGenerator()
		end
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TF: AfterImage"] = function()
	local AfterImage = J.Feint.AfterImage
	for _, r in want("TF") do
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		resetUi()
		local h = heroOnLevel("DUELIST", r[2], HERO_POS)
		local im = Class.make(AfterImage)
		im.pos = cell(3, 4)
		im.sprite = fakeSprite(im, true)
		Dungeon.level.mobs:add(im)
		Actor.add(im)
		local cs = placeMobs(`{cell(4, 4)}:20:20:EH,{cell(3, 3)}:20:20:A`)
		cs[1]:aggro(im)
		local s = {
			`{im:defenseSkill(cs[1])},{im:defenseSkill(cs[2])},{cs[1]:isTargeting(im)},`,
			`{im:add(Class.make(J.Bless))},{im:name() == ""},{im:description() == ""},{im:canInteract(h)},`,
		}
		im:damage(5, cs[1])
		table.insert(s, `{im.HP},{im:isImmune(J.ToxicGas)}`)
		h:spend(1.5)
		im:syncToHero(h)
		local sync = `{Jm.fstr(h:cooldown())}:{Jm.fstr(im:cooldown())}`
		local res = im:act()
		same("TF " .. r[2], r, 3, {
			table.concat(s),
			charLine(h) .. "," .. charsLine(cs),
			sync,
			`{res}:{inActors(im)}:{Dungeon.level.mobs:contains(im)}`,
			table.concat(LOG, "|"),
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TA: AscendBuff"] = function()
	local AscendBuff = J.AscendedForm.AscendBuff
	Actor.clear()
	table.clear(LOG)
	makeLevel()
	resetUi()
	local h = heroOnLevel("CLERIC", "-", HERO_POS)
	Random.pushGenerator(800)
	local ab = Buff.affect(h, AscendBuff)
	ab:reset()
	ab:extend(3)
	ab.spellCasts = 2
	ab.flashCasts = 1
	ab.divineInverventionCast = true
	local s = { `{ab:icon()}:{ab:iconTextDisplay()}:{Jm.fstr(ab:iconFadePercent())}:{ab:desc()} ` }
	h:damage(12, Class.make(J.Rat))
	table.insert(s, charLine(h) .. " ")
	h:damage(40, Class.make(J.Rat))
	table.insert(s, charLine(h) .. " ")
	local back = bundled(ab, Class.make(AscendBuff))
	table.insert(s, `{back.left}:{back.spellCasts}:{back.flashCasts}:{back.divineInverventionCast}:{back:shielding()} `)
	local t = 0
	while t < 14 and ab.target ~= nil do
		ab:act()
		table.insert(s, `{ab.left},`)
		t += 1
	end
	same("TA", want("TA")[1], 2, { table.concat(s), charLine(h), table.concat(LOG, "|"), Random.Int() })
	Random.popGenerator()
	Actor.clear()
	Dungeon.hero = nil
end

tests["TP: LightAlly and PowerBuff"] = function()
	local PowerOfMany = J.PowerOfMany
	for _, r in want("TP") do
		local lvl = tonumber(r[2]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		resetUi()
		heroOnLevel("CLERIC", "-", HERO_POS)
		Random.pushGenerator(900 + lvl)
		local la = Class.make(PowerOfMany.LightAlly, lvl)
		la.pos = cell(5, 4)
		la.sprite = fakeSprite(la, true)
		Dungeon.level.mobs:add(la)
		Actor.add(la)
		local rat = placeMobs(`{cell(6, 4)}:20:20:E`)[1]
		local s = { `{la.cls:name()},{la.HP}/{la.HT},{la._defenseSkill},{la:attackSkill(rat)} ` }
		for _ = 1, 4 do
			table.insert(s, `{la:damageRoll()},`)
		end
		for _ = 1, 4 do
			table.insert(s, `{la:drRoll()},`)
		end
		table.insert(s, " " .. Jm.fstr(la:speed()))
		la.state = la.HUNTING
		table.insert(s, "," .. Jm.fstr(la:speed()))
		la.state = la.WANDERING
		la.pos = cell(3, 4)
		table.insert(s, "," .. Jm.fstr(la:speed()))
		la.pos = cell(6, 6)
		la:defendPos(cell(6, 6))
		table.insert(s, "," .. Jm.fstr(la:speed()))
		la:followHero()
		la:targetChar(rat)
		local back = bundled(la, Class.make(PowerOfMany.LightAlly))
		local saved = `{back.cls:name()}:{back._defenseSkill}:{back.HP}/{back.HT}`
		local pb = Buff.affect(la, PowerOfMany.PowerBuff, 60)
		local texts = `{pb:icon()}:{Jm.fstr(pb:iconFadePercent())}:{PowerOfMany.getPoweredAlly() == la}`
		pb:act()
		local after = `{charLine(la)}:{PowerOfMany.getPoweredAlly() == nil}`
		local res = la:act()
		same("TP " .. lvl, r, 3, {
			table.concat(s),
			saved,
			texts,
			after,
			`{res}:{charLine(la)}:{inActors(la)}`,
			table.concat(LOG, "|"),
			Random.Int(),
		})
		Random.popGenerator()
	end
	Actor.clear()
	Dungeon.hero = nil
end

local TRINITY_CLASSES = {
	"weapon.enchantments.Blazing",
	"weapon.enchantments.Grim",
	"weapon.enchantments.Vampiric",
	"armor.glyphs.Thorns",
	"armor.glyphs.Stone",
	"armor.glyphs.AntiMagic",
	"wands.WandOfFireblast",
	"wands.WandOfRegrowth",
	"wands.WandOfMagicMissile",
	"weapon.missiles.Shuriken",
	"weapon.missiles.darts.PoisonDart",
	"rings.RingOfHaste",
	"artifacts.DriedRose",
	"artifacts.UnstableSpellbook",
	"artifacts.SkeletonKey",
	"artifacts.EtherealChains",
	"artifacts.TalismanOfForesight",
	"artifacts.TimekeepersHourglass",
	"artifacts.ChaliceOfBlood",
	"artifacts.HornOfPlenty",
	"artifacts.AlchemistsToolkit",
	"artifacts.MasterThievesArmband",
	"artifacts.SandalsOfNature",
	"potions.PotionOfHealing",
}

local function itemClass(name: string): any
	local cls = Class.byName("com.shatteredpixel.shatteredpixeldungeon.items." .. name)
	check(cls ~= nil, "no class " .. name)
	return cls
end

tests["TT, TTX, TTP, TTA, TTB: Trinity"] = function()
	local Trinity = J.Trinity
	local ttx = want("TTX")
	local n = 0
	for _, r in want("TT") do
		local he = tonumber(r[2]) :: number
		Actor.clear()
		makeLevel()
		local h = heroOnLevel("CLERIC", if he == 0 then "-" else "HEROIC_ENERGY=" .. he, HERO_POS)
		h.armorAbility = Class.make(Trinity)
		local s = {}
		for _, c in TRINITY_CLASSES do
			table.insert(s, Jm.fstr(Trinity.trinityChargeUsePerEffect(itemClass(c))))
		end
		same("TT " .. he, r, 3, { table.concat(s, ",") })
		for _, c in TRINITY_CLASSES do
			n += 1
			sameCol(`TTX {he} {c}: the class`, c, ttx[n][3])
			sameCol(`TTX {he} {c}`, Trinity.trinityItemUseText(itemClass(c)), ttx[n][4])
		end
	end
	Actor.clear()
	makeLevel()
	local h = heroOnLevel("CLERIC", "-", HERO_POS)
	local tr = Class.make(Trinity)
	h.armorAbility = tr
	placeMobs(`{cell(4, 4)}:20:20:E`)
	for _, r in want("TTP") do
		tr.mindForm = if r[2] == "-" then nil else Class.make(itemClass(r[2]))
		local s = {}
		for _, dst in { "6,4", "6,6", "2,4", "10,4", "1,1" } do
			table.insert(s, `{tr:targetedPos(h, xy(dst))},`)
		end
		same("TTP " .. r[2], r, 3, { table.concat(s) })
	end
	tr.mindForm = nil
	table.clear(LOG)
	local armor = Class.make(J.WarriorArmor)
	armor.charge = 100
	tr:activate(armor, h, nil)
	same("TTA", want("TTA")[1], 2, { table.concat(LOG, "|"), Jm.fstr(armor.charge) })
	local empty = bundled(tr, Class.make(Trinity))
	tr.bodyForm = Class.make(J.Blazing)
	tr.mindForm = Class.make(J.WandOfLightning)
	tr.spiritForm = Class.make(J.RingOfHaste)
	local back = bundled(tr, Class.make(Trinity))
	same("TTB", want("TTB")[1], 2, {
		`{simple(empty.bodyForm)}:{simple(empty.mindForm)}:{simple(empty.spiritForm)}`,
		`{simple(back.bodyForm)}:{simple(back.mindForm)}:{simple(back.spiritForm)}`,
	})
	Actor.clear()
	Dungeon.hero = nil
end

-- SummonElemental.onCast with no free cell beside the hero asks SpiritHawk.class for "no_space"
-- (items/spells/SummonElemental.java:130). The oracle does not cast the spell (its elementals are
-- another package's); the warning is the one Spirit Hawk shows with no space (case 10), and the text
-- is asked of the class, not by its key.
tests["SE: SummonElemental's no-space warning is SpiritHawk's"] = function()
	Actor.clear()
	table.clear(LOG)
	makeLevel()
	local h = heroOnLevel("HUNTRESS", "-", HERO_POS)
	local ring = {}
	for dy = -1, 1 do
		for dx = -1, 1 do
			if dx ~= 0 or dy ~= 0 then
				table.insert(ring, `{HERO_POS + dx + dy * W}:8:8:E`)
			end
		end
	end
	placeMobs(table.concat(ring, ","))
	local Messages = J.Messages
	local get = Messages.get
	local asked = {}
	Messages.get = function(c: any, ...: any): string
		table.insert(asked, c)
		return get(c, ...)
	end
	local ok, err = pcall(function()
		Class.make(J.SummonElemental):onCast(h)
	end)
	Messages.get = get
	if not ok then
		error(err)
	end
	local glog = {}
	for _, l in LOG do
		if string.sub(l, 1, 5) == "glog " then
			table.insert(glog, l)
		end
	end
	check(asked[1] == J.SpiritHawk, "SE: Messages.get is not asked of SpiritHawk.class")
	sameCol("SE: the log", table.concat(glog, "|"), bySeed("CL")["10 1"][1][6])
	Actor.clear()
	Dungeon.hero = nil
end

tests["TSA: AscendBuff's end takes the DivineShields"] = function()
	local AscendBuff = J.AscendedForm.AscendBuff
	local DivineShield = J.DivineIntervention.DivineShield
	for _, r in want("TSA") do
		local left = tonumber(r[2]) :: number
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		resetUi()
		local h = heroOnLevel("CLERIC", "-", HERO_POS)
		local ms = placeMobs(`{cell(4, 4)}:20:20:A,{cell(6, 4)}:20:20:E`)
		local ab = Buff.affect(h, AscendBuff)
		ab:reset()
		ab.left = left
		Buff.affect(h, DivineShield):setShield(10)
		for _, m in ms do
			Buff.affect(m, DivineShield):setShield(5)
		end
		local res = ab:act()
		same("TSA " .. left, r, 3, {
			`{res}:{ab.left}:{ab.target == nil}`,
			charLine(h),
			charLine(ms[1]),
			charLine(ms[2]),
			table.concat(LOG, "|"),
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TSP: PowerBuff paused by the cleric's spells"] = function()
	local PowerOfMany = J.PowerOfMany
	local with = {
		BeamingRayBoost = J.BeamingRay.BeamingRayBoost,
		LifeLinkSpellBuff = J.LifeLinkSpell.LifeLinkSpellBuff,
	}
	for _, r in want("TSP") do
		Actor.clear()
		table.clear(LOG)
		makeLevel()
		resetUi()
		heroOnLevel("CLERIC", "-", HERO_POS)
		local ally = placeMobs(`{cell(5, 4)}:20:20:A`)[1]
		local pb = Buff.affect(ally, PowerOfMany.PowerBuff, 5)
		if with[r[2]] ~= nil then
			Buff.affect(ally, with[r[2]], 3)
		end
		local before = charLine(ally)
		local res = pb:act()
		same("TSP " .. r[2], r, 3, {
			before,
			`{res}:{charLine(ally)}`,
			tostring(PowerOfMany.getPoweredAlly() == ally),
			table.concat(LOG, "|"),
		})
	end
	Actor.clear()
	Dungeon.hero = nil
end

tests["TSS: Power of Many with a Stasis ally"] = function()
	local Stasis = J.Stasis
	Actor.clear()
	table.clear(LOG)
	makeLevel()
	resetUi()
	local h = heroOnLevel("CLERIC", "-", HERO_POS)
	local pom = Class.make(J.PowerOfMany)
	h.armorAbility = pom
	local before = `{str(pom:targetingPrompt())}:{Stasis.getStasisAlly() == nil}`
	local rat = Class.make(J.Rat)
	rat.alignment = J.Char.Alignment.ALLY
	Buff.prolong(h, Stasis.StasisBuff, 30).stasisAlly = rat
	local after = `{str(pom:targetingPrompt())}:{Stasis.getStasisAlly() == rat}`
	local armor = Class.make(J.WarriorArmor)
	armor.charge = 100
	pom:activate(armor, h, cell(5, 4))
	same("TSS", want("TSS")[1], 2, { before, after, Jm.fstr(armor.charge), charLine(h), table.concat(LOG, "|") })
	Actor.clear()
	Dungeon.hero = nil
end

return tests
