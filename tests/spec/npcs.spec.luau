-- The NPCs of the leftovers package (Shopkeeper, ImpShopkeeper, Imp, Wandmaker, Blacksmith,
-- MirrorImage, PrismaticImage) against the original: every line of tests/fixtures/npcs.txt,
-- printed by tools/oracle/NpcsOracle.java (the original compiled unchanged, run headless;
-- bash tools/oracle/run-npcs.sh), is rebuilt here by the same calls on the port, in the same
-- order:
-- - each NPC's constructor fields, defenseSkill, landmark and storeInBundle;
-- - Shopkeeper.sellPrice and canSell for thirteen items at twelve depths, a sealed armour and a
--   cursed equipped weapon; chatText for every hero class and depth, and on the ascent;
-- - a shopkeeper harmed (the warning, the actor that clears the gas within 4 cells, the turn
--   buffer, a debuff, fleeing: the for-sale heaps destroyed or turned into heaps, the landmark
--   removed), its buyback items saved and restored;
-- - the imp shopkeeper's greeting; the imp's turns (the greeting, the reward it held thrown out,
--   fleeing out of sight, the ascent);
-- - Imp.Quest.spawn at depths 17-22 under six seeds (the gate, the six reward options, the draws,
--   the bundle), complete(score) and oldComplete(); Wandmaker.Quest.spawnRoom and spawnWandmaker
--   at depths 6-10 (the type, the wandmaker's cell, the two wands, the draws), active(), the bundle
--   read back and complete(); Blacksmith.Quest.spawn at depths 11-15, generateRewards with and
--   without decks, complete() with dark gold, an equipped cursed pickaxe and the boss, and the
--   troll's turns;
-- - the mirror and prismatic images' numbers (damage, accuracy, evasion, armour rolls, attack
--   delay, reach) for three hero levels, five weapons and rings with armour; an image whose hero
--   is gone; a prismatic image fading out over five turns, and falling into a chasm.
--
-- The world is the oracle's: a 16x16 SewerLevel walled round whose drop() gives each heap a sprite
-- that logs its drops, a new Warrior, recording sprites (a new one logs "resetColor", as Visual's
-- constructor calls it on the oracle's CharSprite), Game.instance with no scene.
--
-- Not reached headless, here or in the oracle: interact() (its windows go to the render thread;
-- the windows are compared by windows_b.spec.luau), CellEmitter (no scene), and the quest rooms of
-- later chapters: the lines name the rooms the original adds (MassGraveRoom, RitualSiteRoom,
-- RotGardenRoom, BlacksmithRoom, AmbitiousImpRoom); while such a room is not ported the port adds
-- none, and the spec takes it out of the expected line (ROOMS below).
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm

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

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- ---------- printing as the oracle prints ----------

local out: { string } = {}
local LOG: { string } = {}

local function str(v: any): string
	if v == nil then
		return "null"
	elseif type(v) == "number" then
		check(v == math.floor(v), "not an int: " .. tostring(v))
		return string.format("%d", v)
	elseif type(v) == "table" and v.name ~= nil and v.ordinal ~= nil then
		return v:name()
	end
	return tostring(v)
end

local function line(...: any)
	local parts = table.pack(...)
	local o = {}
	for i = 1, parts.n do
		o[i] = str(parts[i])
	end
	table.insert(out, table.concat(o, " "))
end

local function esc(s: string?): string
	if s == nil then
		return "null"
	end
	return (string.gsub(string.gsub(s, "\\", "\\\\"), "\n", "\\n"))
end

local function fb(x: number): number
	return (string.unpack("<i4", string.pack("<f", x)))
end

local function name(cls: any): string
	if cls == nil then
		return "-"
	end
	return (string.gsub(Class.name(cls), "^com%.shatteredpixel%.shatteredpixeldungeon%.", ""))
end

local function log(tag: string)
	for _, l in LOG do
		line("EL", tag, esc(l))
	end
	table.clear(LOG)
end

local function bundleOf(o: any): string
	local b = Class.make(J.Bundle)
	b:put(if Class.isA(o, J.Item) then "item" else "b", o)
	return b:toString()
end

local function reread(b: any): any
	return J.Bundle.read(b:toString())
end

local function item(i: any): string
	if i == nil then
		return "null"
	end
	local extra = "-"
	if Class.isA(i, J.Weapon) then
		extra = if i.enchantment == nil then "-" else name(Class.of(i.enchantment))
	end
	if Class.isA(i, J.Armor) then
		extra = if i.glyph == nil then "-" else name(Class.of(i.glyph))
	end
	if Class.isA(i, J.Wand) then
		extra = "c" .. str(i.curCharges) .. "/" .. str(i.maxCharges)
	end
	return table.concat({
		name(Class.of(i)),
		str(i:quantity()),
		str(i:level()),
		tostring(i.cursed),
		tostring(i:isIdentified()),
		extra,
	}, ":")
end

local function items(list: any): string
	if list == nil then
		return "null"
	end
	local o = {}
	for _, i in list do
		table.insert(o, item(i))
	end
	return if #o == 0 then "-" else table.concat(o, ",")
end

-- ---------- the world ----------

-- the oracle's RecSprite: logs what the NPCs show; any other call does nothing
local function recSprite(): any
	local s: any = { visible = false }
	local function add(t: string)
		table.insert(LOG, t)
	end
	function s:showStatusWithIcon(color: number, text: string, _icon: any, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		add("status " .. string.format("%x", color) .. " " .. text)
	end
	function s:showStatus(color: number, text: string, ...: any)
		if select("#", ...) > 0 then
			text = J.Messages.format(text, ...)
		end
		add("status " .. string.format("%x", color) .. " " .. text)
	end
	function s:emitter(): any
		return Class.make(J.Emitter)
	end
	function s:centerEmitter(): any
		return Class.make(J.Emitter)
	end
	function s:place(cell: number)
		add("place " .. str(cell))
	end
	function s:move(from: number, to: number)
		add("move " .. str(from) .. " " .. str(to))
	end
	function s:turnTo(from: number, to: number)
		add("turn " .. str(from) .. " " .. str(to))
	end
	s.add = function(_s: any, state: any)
		add("add " .. state:name())
	end
	s.remove = function(_s: any, state: any)
		add("remove " .. state:name())
	end
	function s:die()
		add("die")
	end
	function s:killAndErase()
		add("killAndErase")
	end
	s.alpha = function(_s: any, a: number)
		add("alpha " .. str(fb(a)))
	end
	function s:resetColor()
		add("resetColor")
	end
	function s:center(): any
		return Class.make(J.PointF)
	end
	-- Visual's constructor calls resetColor on the oracle's CharSprite
	s:resetColor()
	return setmetatable(s, {
		__index = function(_: any, k: any): any
			if k == "parent" or k == "emo" then
				return nil
			end
			return function() end
		end,
	})
end

-- the heap's RecItemSprite
local function recItemSprite(): any
	local s: any = {}
	function s:drop(from: number?)
		table.insert(LOG, if from == nil then "sprite drop" else "sprite drop " .. str(from))
	end
	return setmetatable(s, {
		__index = function(): any
			return function() end
		end,
	})
end

local Dungeon = J.Dungeon
local W, H = 16, 16
local HERO_POS = 13 + 13 * W
local hero: any = nil
local level: any = nil

-- the oracle's world(): the level, the hero (a Warrior), nothing else acting
local function world()
	local Actor = J.Actor
	Actor.clear()
	Actor.resetNextID()
	Dungeon.depth = 6
	Dungeon.branch = 0
	Dungeon.challenges = 0
	Dungeon.gold = 0
	Dungeon.quickslot:reset()
	J.Statistics.reset()
	J.Notes.reset()
	J.Document.unload()
	J.Badges.reset()
	local Terrain = J.Terrain
	local SewerLevel = J.SewerLevel
	local lv = Class.make(SewerLevel)
	-- TestLevel.drop
	lv.drop = function(this: any, it: any, cell: number): any
		local h = SewerLevel.drop(this, it, cell)
		if h.sprite == nil then
			h.sprite = recItemSprite()
		end
		table.insert(LOG, "drop " .. name(Class.of(it)) .. " " .. str(cell) .. " -> " .. str(h.pos))
		return h
	end
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i = 0, lv:length() - 1 do
		local x, y = i % W, i // W
		local wall = x == 0 or y == 0 or x == W - 1 or y == H - 1
		lv.map[i] = if wall then Terrain.WALL else Terrain.EMPTY
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	level = lv
	Dungeon.level = lv
	hero = Class.make(J.Hero)
	hero.heroClass = J.HeroClass.WARRIOR
	hero.pos = HERO_POS
	hero.sprite = recSprite()
	Dungeon.hero = hero
	Actor.add(hero)
	J.Item.curUser = nil
	J.Item.curItem = nil
	table.clear(LOG)
end

local function stateTag(m: any): string
	if m.state == m.SLEEPING then
		return "SLEEPING"
	elseif m.state == m.HUNTING then
		return "HUNTING"
	elseif m.state == m.INVESTIGATING then
		return "INVESTIGATING"
	elseif m.state == m.WANDERING then
		return "WANDERING"
	elseif m.state == m.FLEEING then
		return "FLEEING"
	elseif m.state == m.PASSIVE then
		return "PASSIVE"
	end
	return "?"
end

local function sorted(set: any, f: (any) -> string): string
	local o = {}
	for _, v in set do
		table.insert(o, f(v))
	end
	table.sort(o)
	return if #o == 0 then "-" else table.concat(o, ",")
end

-- ---------- the cases (NpcsOracle) ----------

local NPCS = { "Shopkeeper", "ImpShopkeeper", "Imp", "Wandmaker", "Blacksmith", "MirrorImage", "PrismaticImage" }

local function constructors()
	for _, n in NPCS do
		world()
		local m = Class.make(J[n])
		local props = sorted(m._properties, function(p: any): string
			return p:name()
		end)
		local imm = sorted(m.immunities, name)
		local landmark = m:landmark()
		line(
			"C",
			name(J[n]),
			m.HP,
			m.HT,
			m._defenseSkill,
			m.EXP,
			m.alignment,
			m._actPriority,
			props,
			imm,
			stateTag(m),
			tostring(m.intelligentAlly),
			name(m.spriteClass),
			m:defenseSkill(nil),
			if landmark == nil then "-" else landmark:name(),
			bundleOf(m)
		)
	end
end

local function priced(): { any }
	local l = {}
	table.insert(l, Class.make(J.Dagger))
	table.insert(l, Class.make(J.Dagger):identify():upgrade(2))
	table.insert(l, Class.make(J.Sword):upgrade(1))
	table.insert(l, Class.make(J.PotionOfHealing):quantity(3))
	table.insert(l, Class.make(J.ScrollOfUpgrade))
	table.insert(l, Class.make(J.WandOfMagicMissile):identify())
	table.insert(l, Class.make(J.RingOfAccuracy):upgrade(1))
	table.insert(l, Class.make(J.ThrowingKnife):quantity(4))
	table.insert(l, Class.make(J.LeatherArmor))
	local cursed = Class.make(J.MailArmor)
	cursed.cursed = true
	table.insert(l, cursed)
	table.insert(l, Class.make(J.Pickaxe))
	table.insert(l, Class.make(J.DarkGold):quantity(7))
	table.insert(l, Class.make(J.Gold, 30))
	return l
end

local function prices()
	local Shopkeeper = J.Shopkeeper
	for _, d in { 1, 4, 5, 6, 9, 10, 11, 15, 16, 20, 21, 26 } do
		world()
		Dungeon.depth = d
		for _, i in priced() do
			line("PRICE", d, name(Class.of(i)), Shopkeeper.sellPrice(i), tostring(Shopkeeper.canSell(i)))
		end
	end
	world()
	local sealed = Class.make(J.ClothArmor)
	sealed:affixSeal(Class.make(J.BrokenSeal))
	line("SELL sealed", tostring(Shopkeeper.canSell(sealed)))
	local held = Class.make(J.Sword)
	held.cursed = true
	hero.belongings._weapon = held
	line("SELL cursedEquipped", tostring(Shopkeeper.canSell(held)))
	held.cursed = false
	line("SELL equipped", tostring(Shopkeeper.canSell(held)))
	hero.belongings._weapon = nil
end

local function chats()
	for _, hc in J.HeroClass.values() do
		for _, d in { 6, 7, 11, 16, 20, 21 } do
			world()
			hero.heroClass = hc
			Dungeon.depth = d
			line("CHAT", hc, d, esc(Class.make(J.Shopkeeper):chatText()))
		end
	end
	world()
	J.Buff.affect(hero, J.AscensionChallenge)
	line("CHAT", "ascent", 6, esc(Class.make(J.Shopkeeper):chatText()))
end

local function sale(cell: number, ...: any): any
	local Heap = J.Heap
	local h = Class.make(Heap)
	h.pos = cell
	h.type = Heap.Type.FOR_SALE
	for _, i in { ... } do
		h.items:add(i)
	end
	level.heaps:put(cell, h)
	return h
end

local function heaps(): string
	local o = {}
	for i = 0, level:length() - 1 do
		local h = level.heaps:get(i)
		if h ~= nil then
			table.insert(o, str(i) .. ":" .. h.type:name() .. ":" .. items(h.items))
		end
	end
	return if #o == 0 then "-" else table.concat(o, ";")
end

local function gas(b: any): string
	if b == nil then
		return "null"
	end
	local o = {}
	for i = 0, level:length() - 1 do
		if b.cur[i] > 0 then
			table.insert(o, str(i) .. ":" .. str(b.cur[i]))
		end
	end
	return str(b.volume) .. "[" .. table.concat(o, ",") .. "]"
end

local function notes(): string
	local Notes = J.Notes
	local o = {}
	for _, r in Notes.getRecords(Notes.LandmarkRecord) do
		table.insert(o, r.landmark:name() .. ":" .. str(r:depth()))
	end
	return if #o == 0 then "-" else table.concat(o, ",")
end

local function actors(): string
	local n = 0
	for _ in J.Actor.all() do
		n += 1
	end
	return str(n)
end

local function shop()
	local Actor = J.Actor
	local Blob = J.Blob
	local ToxicGas = J.ToxicGas
	for variant = 0, 3 do
		world()
		Dungeon.depth = 6 + variant * 5
		local pos = 5 + 5 * W
		local s = Class.make(J.Shopkeeper)
		s.pos = pos
		s.sprite = recSprite()
		level.mobs:add(s)
		Actor.add(s)
		J.Notes.add(s:landmark())
		sale(pos + 1, Class.make(J.Dagger))
		sale(pos + 2, Class.make(J.PotionOfHealing), Class.make(J.ScrollOfUpgrade))
		sale(pos + W, Class.make(J.Sword):upgrade(1), Class.make(J.Gold, 10), Class.make(J.LeatherArmor))
		Blob.seed(pos - 1, 30, ToxicGas, level)
		Blob.seed(pos + 2 * W, 20, ToxicGas, level)
		Blob.seed(pos + 4 * W + 1, 10, ToxicGas, level)
		Blob.seed(pos + 5 * W + 3, 7, ToxicGas, level)
		Blob.seed(1 + W, 5, ToxicGas, level)
		level.heroFOV[pos] = variant ~= 3
		line("SHOP", variant, "start", gas(level.blobs:get(ToxicGas)), heaps(), notes(), actors())
		s:damage(5, hero)
		line("SHOP", variant, "harm", s.turnsSinceHarmed, actors())
		log("SHOP " .. variant .. " harm")
		local others = {}
		for _, a in Actor.all() do
			if a ~= hero and a ~= s then
				table.insert(others, a)
			end
		end
		for _, a in others do
			line("SHOP", variant, "cleanser", a._actPriority, tostring(a:act()))
		end
		line("SHOP", variant, "cleansed", gas(level.blobs:get(ToxicGas)), actors())
		if variant == 1 then
			J.Buff.affect(s, J.Poison):set(3)
			line("SHOP", variant, "poison", s.turnsSinceHarmed, s:buffs():size())
		else
			s:damage(5, hero)
		end
		line("SHOP", variant, "again", s.turnsSinceHarmed, tostring(s:isAlive()))
		s:act()
		line("SHOP", variant, "act", s.turnsSinceHarmed, fb(s:cooldown()))
		log("SHOP " .. variant .. " act")
		s.sprite = if variant == 2 then recSprite() else nil
		if variant == 2 then
			s:destroy()
		else
			s:damage(5, hero)
		end
		line("SHOP", variant, "end", s.turnsSinceHarmed, tostring(level.mobs:contains(s)), heaps(), notes(), actors())
		log("SHOP " .. variant .. " end")
		local b = Class.make(J.Bundle)
		s.buybackItems:add(Class.make(J.Dagger):upgrade(1))
		s.buybackItems:add(Class.make(J.PotionOfHealing):quantity(2))
		s:storeInBundle(b)
		local r = Class.make(J.Shopkeeper)
		r:restoreFromBundle(reread(b))
		line("SHOP", variant, "bundle", items(r.buybackItems), r.turnsSinceHarmed, b:toString())
	end
end

local function impShop()
	for asc = 0, 1 do
		world()
		Dungeon.depth = 20
		if asc == 1 then
			J.Buff.affect(hero, J.AscensionChallenge)
		end
		local s = Class.make(J.ImpShopkeeper)
		s.pos = 5 + 5 * W
		s.sprite = recSprite()
		level.mobs:add(s)
		J.Actor.add(s)
		for turn = 0, 2 do
			level.heroFOV[s.pos] = turn > 0
			s:act()
			line("IMPSHOP", asc, turn, tostring(s.seenBefore), fb(s:cooldown()))
			log("IMPSHOP " .. asc .. " " .. turn)
		end
	end
end

local function quest(q: any): string
	local b = Class.make(J.Bundle)
	q.storeInBundle(b)
	return b:toString()
end

local function rooms(list: any): string
	local o = {}
	for _, r in list do
		table.insert(o, name(Class.of(r)))
	end
	return if #o == 0 then "-" else table.concat(o, ",")
end

local function impNode(old: boolean, given: boolean, completed: boolean, alternative: boolean, score: number): any
	local Bundle = J.Bundle
	local node = Class.make(Bundle)
	node:put("spawned", true)
	node:put("old_quest", old)
	node:put("alternative", alternative)
	node:put("given", given)
	node:put("completed", completed)
	node:put("hazard_freebies", 1)
	node:put("score", score)
	node:put("reward_options", Class.make(J.ArrayList))
	node:put("mirror_used", false)
	local b = Class.make(Bundle)
	b:put("demon", node)
	return b
end

local function imp()
	local Random = J.Random
	local Imp = J.Imp
	local Quest = Imp.Quest
	local Statistics = J.Statistics
	for seed = 1, 6 do
		for d = 17, 22 do
			world()
			Dungeon.depth = d
			Quest.reset()
			Random.pushGenerator(seed)
			J.Generator.fullReset()
			local rs = Quest.spawn(Class.make(J.ArrayList))
			local nxt = Random.Int(1000)
			Random.popGenerator()
			line("IMPQ", seed, d, rooms(rs), items(Quest.rewardOptions), nxt, quest(Quest))
		end
	end
	for _, score in { 0, 999, 1000, 3999, 4000, 6000 } do
		world()
		Quest.reset()
		Quest.restoreFromBundle(reread(impNode(false, true, false, false, 0)))
		Statistics.questScores[3] = 50
		J.Notes.add(J.Notes.Landmark.IMP)
		Quest.complete(score)
		line(
			"IMPC",
			score,
			tostring(Quest.isCompleted()),
			tostring(Quest.earnedShop()),
			tostring(Quest.given()),
			tostring(Quest.isOld()),
			Statistics.questScores[3],
			Class.make(Imp):landmark(),
			notes(),
			quest(Quest)
		)
	end
	for alt = 0, 1 do
		world()
		Quest.reset()
		Quest.restoreFromBundle(reread(impNode(true, true, false, alt == 1, 0)))
		Quest.oldComplete()
		line(
			"IMPO",
			alt,
			tostring(Quest.isCompleted()),
			tostring(Quest.earnedShop()),
			tostring(Quest.isOld()),
			Statistics.questScores[3],
			quest(Quest)
		)
	end
	for variant = 0, 3 do
		world()
		Dungeon.depth = 18
		Quest.reset()
		if variant >= 1 then
			Quest.restoreFromBundle(
				reread(impNode(false, variant >= 2, variant >= 2, false, if variant == 3 then 2000 else 500))
			)
		end
		if variant == 2 then
			Quest.reward = Class.make(J.Dagger):upgrade(3)
		end
		local m = Class.make(Imp)
		m.pos = 5 + 5 * W
		m.sprite = recSprite()
		level.mobs:add(m)
		J.Actor.add(m)
		m.fieldOfView = J.JArray.new(level:length(), false)
		for turn = 0, 3 do
			level.visited[m.pos] = turn ~= 2
			level.heroFOV[m.pos] = turn > 0
			if turn == 3 and variant == 0 then
				J.Buff.affect(hero, J.AscensionChallenge)
			end
			Random.pushGenerator(70 + variant * 4 + turn)
			m:act()
			local nxt = Random.Int(1000)
			Random.popGenerator()
			line(
				"IMPA",
				variant,
				turn,
				tostring(m.seenBefore),
				tostring(m:isAlive()),
				tostring(level.mobs:contains(m)),
				heaps(),
				item(Quest.reward),
				nxt
			)
			log("IMPA " .. variant .. " " .. turn)
			if not m:isAlive() or not level.mobs:contains(m) then
				break
			end
		end
	end
end

-- the test level as a RegularLevel with one room over all of it, an entrance, a door, a trap and
-- special floor (NpcsOracle.questLevel)
local function questLevel(): any
	local Terrain = J.Terrain
	local room = Class.make(J.EmptyRoom)
	room:set(0, 0, W - 1, H - 1)
	local rs = Class.make(J.ArrayList)
	rs:add(room)
	level._rooms = rs
	local LevelTransition = J.LevelTransition
	level.transitions:add(Class.make(LevelTransition, level, 4 + 4 * W, LevelTransition.Type.REGULAR_ENTRANCE))
	level.map[3 * W] = Terrain.DOOR
	level.map[6 + 2 * W] = Terrain.EMPTY_SP
	level.map[7 + 7 * W] = Terrain.WALL
	level:setTrap(Class.make(J.WornDartTrap):reveal(), 8 + 8 * W)
	level.map[8 + 8 * W] = Terrain.TRAP
	level:buildFlagMaps()
	return room
end

-- what the bundle of a quest node holds under `key`, or nil
local function nodeValue(q: any, node: string, key: string): any
	local b = Class.make(J.Bundle)
	q.storeInBundle(b)
	local n = b:getBundle(node)
	return if n:contains(key) then n:getInt(key) else nil
end

local function wandmaker()
	local Random = J.Random
	local Quest = J.Wandmaker.Quest
	local Statistics = J.Statistics
	for seed = 1, 6 do
		for d = 6, 10 do
			world()
			Dungeon.depth = d
			Quest.reset()
			Random.pushGenerator(seed)
			J.Generator.fullReset()
			local rs = Quest.spawnRoom(Class.make(J.ArrayList))
			local room = questLevel()
			Quest.spawnWandmaker(level, room)
			local npc = "-"
			for _, m in level.mobs do
				npc = name(Class.of(m)) .. "@" .. str(m.pos)
			end
			local nxt = Random.Int(1000)
			Random.popGenerator()
			-- the private questRoomSpawned and type: the wandmaker is placed exactly when the room
			-- was spawned, and the quest's bundle then holds its type (0 otherwise, as reset left it)
			local spawned = npc ~= "-"
			local qtype = if spawned then nodeValue(Quest, "wandmaker", "type") else 0
			line(
				"WANDQ",
				seed,
				d,
				rooms(rs),
				tostring(spawned),
				qtype,
				npc,
				item(Quest.wand1),
				item(Quest.wand2),
				nxt,
				quest(Quest)
			)
			if Quest.wand1 == nil then
				continue
			end
			local before = Quest.active()
			J.Buff.affect(hero, J.CorpseDust.DustGhostSpawner)
			local after = Quest.active()
			Statistics.questScores[1] = 0
			J.Notes.add(J.Notes.Landmark.WANDMAKER)
			local saved = Class.make(J.Bundle)
			Quest.storeInBundle(saved)
			Quest.reset()
			Quest.restoreFromBundle(reread(saved))
			local again = quest(Quest)
			Quest.complete()
			line(
				"WANDC",
				seed,
				d,
				tostring(before),
				tostring(after),
				Statistics.questScores[1],
				notes(),
				tostring(Quest.active()),
				again
			)
		end
	end
end

local function smithNode(
	given: boolean,
	bossBeaten: boolean,
	completed: boolean,
	favor: number,
	pickaxe: boolean,
	free: boolean
): any
	local Bundle = J.Bundle
	local node = Class.make(Bundle)
	node:put("spawned", true)
	node:put("type", 2)
	node:put("given", given)
	node:put("started", true)
	node:put("boss_beaten", bossBeaten)
	node:put("completed", completed)
	node:put("favor", favor)
	if pickaxe then
		node:put("pickaxe", Class.make(J.Pickaxe))
	end
	node:put("free_pickaxe", free)
	node:put("reforges", 1)
	node:put("hardens", 0)
	node:put("upgrades", 2)
	node:put("smiths", 0)
	local b = Class.make(Bundle)
	b:put("blacksmith", node)
	return b
end

local function smith(): string
	local Q = J.Blacksmith.Quest
	return table.concat({
		str(Q.Type()),
		tostring(Q.given()),
		tostring(Q.started()),
		tostring(Q.bossBeaten()),
		tostring(Q.completed()),
		str(Q.favor),
		item(Q.pickaxe),
		tostring(Q.freePickaxe),
		tostring(Q.rewardsAvailable()),
		items(Q.smithRewards),
		if Q.smithEnchant == nil then "-" else name(Class.of(Q.smithEnchant)),
		if Q.smithGlyph == nil then "-" else name(Class.of(Q.smithGlyph)),
	}, " ")
end

local function blacksmith()
	local Random = J.Random
	local Blacksmith = J.Blacksmith
	local Quest = Blacksmith.Quest
	local Statistics = J.Statistics
	for seed = 1, 6 do
		for d = 11, 15 do
			world()
			Dungeon.depth = d
			Quest.reset()
			Random.pushGenerator(seed)
			J.Generator.fullReset()
			local rs = Quest.spawn(Class.make(J.ArrayList))
			local nxt = Random.Int(1000)
			Random.popGenerator()
			line("SMITHQ", seed, d, rooms(rs), smith(), nxt, quest(Quest))
		end
	end
	for seed = 7, 12 do
		world()
		Dungeon.depth = 13
		Random.pushGenerator(seed)
		J.Generator.fullReset()
		Quest.generateRewards(seed % 2 == 0)
		local nxt = Random.Int(1000)
		Random.popGenerator()
		line("SMITHR", seed, smith(), nxt)
	end
	for _, gold in { 0, 10, 45 } do
		for boss = 0, 1 do
			for equipped = 0, 1 do
				world()
				Quest.reset()
				Quest.restoreFromBundle(reread(smithNode(true, boss == 1, false, 0, false, false)))
				Statistics.questScores[2] = 100
				if gold > 0 then
					Class.make(J.DarkGold):quantity(gold):collect(hero.belongings.backpack)
				end
				local pick = Class.make(J.Pickaxe)
				if equipped == 1 then
					pick.cursed = true
					hero.belongings._weapon = pick
				else
					pick:collect(hero.belongings.backpack)
				end
				J.Notes.add(J.Notes.Landmark.TROLL)
				Quest.complete()
				local left = hero.belongings:getItem(J.DarkGold)
				local wep = hero.belongings._weapon
				line(
					"SMITHC",
					gold,
					boss,
					equipped,
					smith(),
					Statistics.questScores[2],
					if left == nil then 0 else left:quantity(),
					if wep == nil then "-" else name(Class.of(wep)),
					tostring(pick.cursed),
					tostring(hero.belongings:getItem(J.Pickaxe) == nil),
					Class.make(Blacksmith):landmark()
				)
				log("SMITHC " .. gold .. " " .. boss .. " " .. equipped)
			end
		end
	end
	for variant = 0, 2 do
		world()
		Quest.reset()
		Quest.restoreFromBundle(
			reread(smithNode(true, false, variant > 0, if variant == 1 then 500 else 0, false, false))
		)
		J.Notes.add(J.Notes.Landmark.TROLL)
		local b = Class.make(Blacksmith)
		b.pos = 5 + 5 * W
		b.sprite = recSprite()
		level.mobs:add(b)
		J.Actor.add(b)
		b:act()
		line("SMITHA", variant, smith(), notes(), b:landmark(), quest(Quest))
		log("SMITHA " .. variant)
	end
end

local function imageWeapon(w: number): any
	if w == 1 then
		return Class.make(J.Dagger)
	elseif w == 2 then
		return Class.make(J.Sword):upgrade(2)
	elseif w == 3 then
		return Class.make(J.Spear)
	elseif w == 4 then
		return Class.make(J.Greataxe)
	end
	return nil
end

local function images()
	local Random = J.Random
	local MirrorImage = J.MirrorImage
	local PrismaticImage = J.PrismaticImage
	for _, lvl in { 1, 6, 12 } do
		for w = 0, 4 do
			for rings = 0, 1 do
				world()
				hero.lvl = lvl
				hero.belongings._weapon = imageWeapon(w)
				if rings == 1 then
					Class.make(J.RingOfAccuracy):upgrade(2):activate(hero)
					Class.make(J.RingOfEvasion):upgrade(1):activate(hero)
					hero.belongings._armor = Class.make(J.LeatherArmor):upgrade(1)
				end
				local m = Class.make(MirrorImage)
				m.pos = 5 + 5 * W
				m:duplicate(hero)
				local target = Class.make(MirrorImage)
				target.pos = 5 + 7 * W
				Random.pushGenerator(100 + lvl * 10 + w * 2 + rings)
				local dmg, dr = {}, {}
				for i = 1, 5 do
					dmg[i] = str(m:damageRoll())
				end
				for i = 1, 5 do
					dr[i] = str(m:drRoll())
				end
				local nxt = Random.Int(1000)
				Random.popGenerator()
				line(
					"MIRROR",
					lvl,
					w,
					rings,
					table.concat(dmg, ","),
					m:attackSkill(target),
					m:defenseSkill(nil),
					table.concat(dr, ","),
					fb(m:attackDelay()),
					tostring(m:canAttack(target)),
					tostring(m:buff(MirrorImage.MirrorInvis) ~= nil),
					nxt,
					bundleOf(m)
				)

				local p = Class.make(PrismaticImage)
				p.pos = 6 + 5 * W
				p:duplicate(hero, 7)
				Random.pushGenerator(200 + lvl * 10 + w * 2 + rings)
				dmg, dr = {}, {}
				for i = 1, 5 do
					dmg[i] = str(p:damageRoll())
				end
				for i = 1, 5 do
					dr[i] = str(p:drRoll())
				end
				nxt = Random.Int(1000)
				Random.popGenerator()
				line(
					"PRISM",
					lvl,
					w,
					rings,
					p.HP,
					p.HT,
					table.concat(dmg, ","),
					p:attackSkill(target),
					p:defenseSkill(nil),
					table.concat(dr, ","),
					nxt,
					bundleOf(p)
				)
			end
		end
	end
	world()
	local gone = Class.make(J.Bundle)
	local lost = Class.make(MirrorImage)
	lost:storeInBundle(gone)
	gone:put("hero_id", 9999)
	lost = Class.make(MirrorImage)
	lost:restoreFromBundle(reread(gone))
	lost.pos = 5 + 5 * W
	lost.sprite = recSprite()
	level.mobs:add(lost)
	J.Actor.add(lost)
	lost:act()
	line("MIRRORLOST", tostring(lost:isAlive()), tostring(level.mobs:contains(lost)))
	log("MIRRORLOST")
	for chasm = 0, 1 do
		world()
		local p = Class.make(PrismaticImage)
		p.pos = 5 + 5 * W
		p:duplicate(hero, 6)
		p.armTier = hero:tier()
		p.sprite = recSprite()
		level.mobs:add(p)
		J.Actor.add(p)
		p.HP = 0
		p:die(if chasm == 1 then J.Chasm else nil)
		p:die(nil)
		line("PRISMDIE", chasm, p.deathTimer, tostring(p:isActive()), tostring(level.mobs:contains(p)), bundleOf(p))
		log("PRISMDIE " .. chasm)
		if chasm == 0 then
			for turn = 0, 5 do
				p:act()
				line(
					"PRISMDIE",
					chasm,
					"turn",
					turn,
					p.deathTimer,
					tostring(p:isActive()),
					tostring(level.mobs:contains(p)),
					fb(p:cooldown())
				)
				log("PRISMDIE " .. chasm .. " " .. turn)
			end
		end
	end
end

-- weapons whose accuracy factor is not 1 (the last one Wayward, held by an image under its buff)
local function accWeapon(w: number): any
	if w == 0 then
		return Class.make(J.Mace)
	elseif w == 1 then
		return Class.make(J.HandAxe):upgrade(1)
	elseif w == 2 then
		return Class.make(J.Sickle)
	elseif w == 3 then
		return Class.make(J.Flail)
	elseif w == 4 then
		return Class.make(J.Cudgel)
	elseif w == 5 then
		return Class.make(J.WarHammer):upgrade(3)
	end
	return Class.make(J.Mace):enchant(Class.make(J.Wayward))
end

-- armors whose evasion factor for an image is not the evasion it is given: augments and Stone
local function evaArmor(a: number): any
	local Augment = J.Armor.Augment
	local armor
	if a == 0 then
		armor = Class.make(J.LeatherArmor)
		armor.augment = Augment.EVASION
	elseif a == 1 then
		armor = Class.make(J.LeatherArmor):upgrade(2)
		armor.augment = Augment.EVASION
	elseif a == 2 then
		armor = Class.make(J.LeatherArmor):upgrade(1)
		armor.augment = Augment.DEFENSE
	elseif a == 3 then
		armor = Class.make(J.MailArmor):upgrade(3)
		armor.augment = Augment.DEFENSE
	elseif a == 4 then
		armor = Class.make(J.LeatherArmor):inscribe(Class.make(J.Stone))
	elseif a == 5 then
		armor = Class.make(J.MailArmor):upgrade(2):inscribe(Class.make(J.Swiftness))
		armor.augment = Augment.EVASION
	else
		armor = Class.make(J.ClothArmor)
	end
	return armor
end

-- a mirror image's attack skill with the weapon's accuracy factor; a prismatic image's defense
-- skill with the armor's evasion factor
local function imageFactors()
	local MirrorImage = J.MirrorImage
	local PrismaticImage = J.PrismaticImage
	local Wayward = J.Wayward
	for _, lvl in { 1, 7, 13 } do
		for rings = 0, 1 do
			for w = 0, 6 do
				world()
				hero.lvl = lvl
				hero.belongings._weapon = accWeapon(w)
				if rings == 1 then
					Class.make(J.RingOfAccuracy):upgrade(2):activate(hero)
				end
				local m = Class.make(MirrorImage)
				m.pos = 5 + 5 * W
				m:duplicate(hero)
				if w == 6 then
					J.Buff.prolong(m, Wayward.WaywardBuff, Wayward.WaywardBuff.DURATION)
				end
				local target = Class.make(J.Rat)
				target.pos = 5 + 7 * W
				line("MIRRORACC", lvl, rings, w, item(hero.belongings._weapon), m:attackSkill(target))
			end
			for a = 0, 6 do
				world()
				hero.lvl = lvl
				if rings == 1 then
					Class.make(J.RingOfEvasion):upgrade(1):activate(hero)
				end
				hero.belongings._armor = evaArmor(a)
				local p = Class.make(PrismaticImage)
				p.pos = 6 + 5 * W
				p:duplicate(hero, 7)
				line(
					"PRISMEVA",
					lvl,
					rings,
					a,
					item(hero.belongings._armor),
					hero.belongings._armor.augment:name(),
					p:defenseSkill(nil)
				)
			end
		end
	end
end

local function buffsOf(ch: any): string
	local s = {}
	for _, b in ch:buffs() do
		table.insert(s, name(Class.of(b)) .. ":" .. str(fb(b:cooldown())))
	end
	-- the oracle's TreeSet: Java's String order, the code-unit order of these ASCII names
	table.sort(s)
	return if #s == 0 then "-" else table.concat(s, ",")
end

local function procWeapon(w: number): any
	if w == 1 then
		return Class.make(J.Dagger)
	elseif w == 2 then
		return Class.make(J.Sword):upgrade(2):enchant(Class.make(J.Chilling))
	elseif w == 3 then
		return Class.make(J.Sword):enchant(Class.make(J.Vampiric))
	elseif w == 4 then
		return Class.make(J.Mace):enchant(Class.make(J.Wayward))
	end
	return nil
end

-- A mirror image hitting a rat four times, unarmed and with the hero's (enchanted) weapons. The
-- branch where the hit kills the hero (Dungeon.fail and the kill message) needs the hero dead from
-- an enchantment, which a headless original cannot reach (Hero.die shows the game-over scene), so
-- the oracle leaves it out; the unarmed branch's BodyForm and HolyWeapon need the cleric's spells,
-- a later package, and both sides run it with neither buff.
local function imageProcs()
	local Random = J.Random
	local MirrorImage = J.MirrorImage
	for w = 0, 4 do
		for passive = 0, 1 do
			world()
			hero.belongings._weapon = procWeapon(w)
			local rat = Class.make(J.Rat)
			rat.pos = 5 + 6 * W
			rat.sprite = recSprite()
			if passive == 1 then
				rat.state = rat.PASSIVE
			end
			level.mobs:add(rat)
			J.Actor.add(rat)
			local m = Class.make(MirrorImage)
			m.pos = 5 + 5 * W
			m.sprite = recSprite()
			m:duplicate(hero)
			m.HT = 20
			m.HP = 5
			for i = 0, 3 do
				Random.pushGenerator(300 + w * 10 + passive * 4 + i)
				local dmg = m:attackProc(rat, 6 + i)
				local nxt = Random.Int(1000)
				Random.popGenerator()
				line(
					"MIRRORPROC",
					w,
					passive,
					i,
					dmg,
					tostring(m:buff(MirrorImage.MirrorInvis) ~= nil),
					stateTag(rat),
					tostring(rat.enemy == m),
					rat.HP,
					buffsOf(rat),
					m.HP,
					buffsOf(m),
					nxt
				)
				log("MIRRORPROC " .. w .. " " .. passive .. " " .. i)
			end
		end
	end
end

-- ---------- running and comparing ----------

-- a JSON text as a canonical string: keys sorted, numbers as digits
local function canon(v: any): string
	local Json = J.Json
	local t = type(v)
	if t == "string" then
		return string.format("%q", v)
	elseif t == "number" then
		if v == math.floor(v) and math.abs(v) < 2 ^ 53 then
			return string.format("%d", v)
		end
		return Jm.dstr(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif getmetatable(v) == Json.Array then
		local o = {}
		for i = 0, v:length() - 1 do
			o[i + 1] = canon(v:opt(i))
		end
		return "[" .. table.concat(o, ",") .. "]"
	elseif getmetatable(v) == Json.Object then
		local keys = {}
		for _, k in v:keys() do
			-- a missile weapon's set id is drawn from a secure random generator, in both
			if k ~= "set_id" then
				table.insert(keys, k)
			end
		end
		table.sort(keys)
		local o = {}
		for i, k in keys do
			o[i] = k .. ":" .. canon(v:opt(k))
		end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return tostring(v)
end

-- a line whose last part is a bundle, with the bundle made canonical
local function canonLine(l: string): string
	local at = string.find(l, " {", 1, true)
	if at == nil then
		return l
	end
	local ok, v = pcall(J.Json.decode, string.sub(l, at + 1))
	if not ok then
		return l
	end
	return string.sub(l, 1, at) .. canon(v)
end

-- the quest rooms of later chapters: while one is not ported, the port adds none (see the header)
local function portedRooms(field: string): string
	if field == "-" then
		return field
	end
	local o = {}
	for r in string.gmatch(field, "[^,]+") do
		if J.has(string.match(r, "([^%.]+)$") :: string) then
			table.insert(o, r)
		end
	end
	return if #o == 0 then "-" else table.concat(o, ",")
end

-- The quest rooms that are StandardRooms draw their size category as they are made: while one is
-- not ported, the port makes no room and so does not draw it, and everything after the room on
-- that line (and on the WANDC line of the same case) is left out of the comparison; the gate, the
-- room (and the wandmaker's quest type, drawn before the room) are still compared.
local DRAWING_ROOMS: { [string]: boolean } = { BlacksmithRoom = true, RitualSiteRoom = true }
local KEEP: { [string]: number } = { WANDQ = 6, SMITHQ = 4, WANDC = 3 }
local shifted: { [string]: boolean } = {}

local function words(l: string): { string }
	local w = {}
	for x in string.gmatch(l, "%S+") do
		table.insert(w, x)
	end
	return w
end

-- a line cut to what can be compared (see DRAWING_ROOMS)
local function comparable(l: string): string
	local w = words(l)
	local tag = w[1]
	local key = if tag == "WANDC" then "WANDQ" else tag
	if KEEP[tag] ~= nil and shifted[key .. " " .. w[2] .. " " .. w[3]] then
		return table.concat(w, " ", 1, KEEP[tag])
	end
	return l
end

local wanted: { string } = {}
for l in string.gmatch(fs.readFile("tests/fixtures/npcs.txt"), "[^\r\n]+") do
	local tag = string.match(l, "^(%S+)")
	if tag == "IMPQ" or tag == "WANDQ" or tag == "SMITHQ" then
		local w = words(l)
		for r in string.gmatch(w[4], "[^,]+") do
			local simple = string.match(r, "([^%.]+)$") :: string
			if DRAWING_ROOMS[simple] and not J.has(simple) then
				shifted[tag .. " " .. w[2] .. " " .. w[3]] = true
			end
		end
		w[4] = portedRooms(w[4])
		l = table.concat(w, " ")
	end
	table.insert(wanted, canonLine(l))
end

local ran = false
local function runAll()
	if ran then
		return
	end
	ran = true
	local Game = J.Game
	local saved = { instance = Game.instance, hero = Dungeon.hero, level = Dungeon.level, depth = Dungeon.depth }
	-- a Game with no scene, as the oracle's
	Game.instance = { _scene = nil }
	local listener = function(text: string): boolean
		table.insert(LOG, "glog " .. text)
		return false
	end
	J.GLog.update:add(listener)
	local ok, err = xpcall(function()
		world()
		constructors()
		prices()
		chats()
		shop()
		impShop()
		imp()
		wandmaker()
		blacksmith()
		images()
		imageFactors()
		imageProcs()
	end, debug.traceback)
	J.GLog.update:remove(listener)
	Game.instance = saved.instance
	Dungeon.hero, Dungeon.level, Dungeon.depth = saved.hero, saved.level, saved.depth
	J.Actor.clear()
	J.Random.resetGenerators()
	for i, l in out do
		out[i] = canonLine(l)
	end
	if not ok then
		error(err, 0)
	end
end

-- the lines of the given tags (and their EL lines), wanted and got, compared in order
local function compare(tags: { string })
	runAll()
	local set = {}
	for _, t in tags do
		set[t] = true
	end
	local function pick(lines: { string }): { string }
		local o = {}
		for _, l in lines do
			local tag, second = string.match(l, "^(%S+) (%S+)")
			if set[tag] or (tag == "EL" and set[second]) then
				table.insert(o, l)
			end
		end
		return o
	end
	local w, g = pick(wanted), pick(out)
	for i, l in w do
		w[i] = comparable(l)
	end
	for i, l in g do
		g[i] = comparable(l)
	end
	check(#w > 0, "no " .. table.concat(tags, ",") .. " lines in the fixture")
	local bad = {}
	for i = 1, math.max(#w, #g) do
		if w[i] ~= g[i] then
			table.insert(bad, `\n got  {g[i]}\n want {w[i]}`)
		end
	end
	if #bad > 0 then
		error(`{#bad} of {#w} lines differ from Java:` .. table.concat(bad, "", 1, math.min(#bad, 4)), 2)
	end
end

local tests: { [string]: () -> () } = {}

tests["each NPC is made and saved as the original's"] = function()
	compare({ "C" })
end
tests["the shopkeeper prices and refuses items as the original"] = function()
	compare({ "PRICE", "SELL" })
end
tests["the shopkeeper talks as the original"] = function()
	compare({ "CHAT" })
end
tests["a harmed shopkeeper warns, cleans the gas, flees and closes the shop"] = function()
	compare({ "SHOP" })
end
tests["the imp shopkeeper greets the hero"] = function()
	compare({ "IMPSHOP" })
end
tests["the imp's quest spawns, completes and is saved as the original's"] = function()
	compare({ "IMPQ", "IMPC", "IMPO" })
end
tests["the imp's turns are the original's"] = function()
	compare({ "IMPA" })
end
tests["the wandmaker's quest spawns, is active, completes and is saved as the original's"] = function()
	compare({ "WANDQ", "WANDC" })
end
tests["the blacksmith's quest spawns, rewards and completes as the original's"] = function()
	compare({ "SMITHQ", "SMITHR", "SMITHC", "SMITHA" })
end
tests["mirror and prismatic images fight with the hero's numbers"] = function()
	compare({ "MIRROR", "PRISM" })
end
tests["an image's attack skill takes the weapon's accuracy, a prismatic image's evasion the armor's"] = function()
	compare({ "MIRRORACC", "PRISMEVA" })
end
tests["a mirror image's hit drops its invisibility, aggroes and procs the hero's weapon as the original's"] = function()
	compare({ "MIRRORPROC" })
end
tests["an image without its hero, and a prismatic image dying, as the original's"] = function()
	compare({ "MIRRORLOST", "PRISMDIE" })
end
tests["every line of the fixture is compared"] = function()
	runAll()
	check(#out == #wanted, `{#out} lines made, the fixture has {#wanted}`)
end

return tests
