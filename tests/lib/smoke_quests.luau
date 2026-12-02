-- The quest givers, shops and specials of the smoke run (tests/lib/smoke_play.luau): the Ghost
-- (its quest boss fought, the reward chosen), the Wandmaker (the quest item found or, when headless
-- cannot reach it, given, the wand chosen), the Blacksmith (the quest taken, the mine entered and
-- left through its transitions, its boss fought), the Imp (the quest taken, the vault entered,
-- left with the escape crystal), shops (an item bought, one sold), and an alchemy pot (three seeds
-- brewed in AlchemyScene). Everything goes through taps, windows and the game's own transitions.
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local C = require("./smoke_client")
local I = C.internal

local M = {}

local function named(m: any, name: string): boolean
	return Class.simpleName(Class.of(m) :: any) == name
end

local function findMob(pred: (any) -> boolean): any
	for _, m in J.Dungeon.level.mobs do
		if m:isAlive() and pred(m) then
			return m
		end
	end
	return nil
end

-- the hero put next to a char, then the char tapped (Hero.handle: Interact or attack)
local function nextTo(ch: any): boolean
	local Dungeon, Actor = J.Dungeon, J.Actor
	local l = Dungeon.level
	if l:adjacent(ch.pos, Dungeon.hero.pos) then
		return true
	end
	for _, d in J.PathFinder.NEIGHBOURS8 do
		local c = ch.pos + d
		if c >= 0 and c < l:length() and l.passable[c] and not l.pit[c] and Actor.findChar(c) == nil then
			I.putHero(c)
			I.settle()
			return l:adjacent(ch.pos, Dungeon.hero.pos)
		end
	end
	return false
end

local function talk(Act: any, npc: any): boolean
	for _ = 1, 3 do
		if not nextTo(npc) then
			I.note("no free cell next to " .. Class.simpleName(Class.of(npc) :: any))
			return false
		end
		I.clickCell(npc.pos)
		C.frame()
		if Act.handleWindows() > 0 then
			return true
		end
	end
	I.log(
		string.format(
			"%s did not answer: hero %d, it %d, adjacent %s",
			Class.simpleName(Class.of(npc) :: any),
			J.Dungeon.hero.pos,
			npc.pos,
			tostring(J.Dungeon.level:adjacent(npc.pos, J.Dungeon.hero.pos))
		)
	)
	return false
end

-- a mob fought by taps, then hurt through its damage() until it dies
local function kill(Act: any, m: any)
	local hero = J.Dungeon.hero
	if nextTo(m) then
		for _ = 1, 3 do
			if not m:isAlive() or not I.inGame() then
				break
			end
			I.clickCell(m.pos)
			Act.handleWindows()
		end
	end
	-- what only a pickaxe can hurt (the crystal spire, the geomancer in its rock armor) is hurt by
	-- the hero's pickaxe; what nothing can hurt yet (the geomancer guarded by its sappers) waits
	-- while its guards are hurt
	local pick = hero.belongings:getItem(J.Pickaxe)
	for _ = 1, 30 do
		if not m:isAlive() or not I.inGame() then
			break
		end
		if not m:isInvulnerable(J.Hero) then
			m:damage(math.max(1, m.HT // 3), hero)
		elseif pick ~= nil and not m:isInvulnerable(J.Pickaxe) then
			m:damage(math.max(1, m.HT // 3), pick)
		else
			for _, o in J.Dungeon.level.mobs do
				if
					o ~= m
					and o:isAlive()
					and o.alignment == J.Char.Alignment.ENEMY
					and not o:isInvulnerable(J.Hero)
				then
					o:damage(o.HT, hero)
				end
			end
		end
		Act.wait()
	end
	I.check(not m:isAlive(), Class.simpleName(Class.of(m) :: any) .. " was killed")
end

-- the transition of a type taken as stairs are, its question answered yes; true when the floor
-- (or branch) changed
local function takeTransition(Act: any, ctx: any, typ: any): boolean
	local Dungeon = J.Dungeon
	local t = Dungeon.level:getTransition(typ)
	if t == nil then
		return false
	end
	local depth, branch = Dungeon.depth, Dungeon.branch
	local cell = t:cell()
	I.putHero(cell)
	I.settle()
	for _ = 1, 3 do
		if not I.inGame() then
			break
		end
		I.clickCell(cell)
		Act.handleWindows()
		-- a question answered yes starts the switch on a later frame
		for _ = 1, 30 do
			if not I.inGame() then
				break
			end
			C.frame()
		end
	end
	if I.inGame() then
		return false
	end
	ctx.waitGame(2000)
	return Dungeon.depth ~= depth or Dungeon.branch ~= branch
end

function M.ghost(Act: any)
	local Ghost = J.Ghost
	local ghost = findMob(function(m: any): boolean
		return Class.isA(m, Ghost)
	end)
	if ghost == nil then
		return
	end
	I.log("the Ghost's quest")
	local function questBoss(): any
		return findMob(function(m: any): boolean
			return named(m, "FetidRat") or named(m, "GnollTrickster") or named(m, "GreatCrab")
		end)
	end
	-- the ghost wanders: asked again while it has moved off
	for _ = 1, 3 do
		talk(Act, ghost)
		if questBoss() ~= nil or not ghost:isAlive() then
			break
		end
	end
	local boss = questBoss()
	if not I.check(boss ~= nil, "the Ghost's quest boss came") then
		return
	end
	kill(Act, boss)
	ghost = findMob(function(m: any): boolean
		return Class.isA(m, Ghost)
	end)
	if I.check(ghost ~= nil, "the Ghost waits for the hero") then
		local before = J.Dungeon.hero.belongings.backpack.items:size()
		talk(Act, ghost)
		I.check(J.Dungeon.hero.belongings.backpack.items:size() > before, "the Ghost's reward was taken")
	end
end

function M.wandmaker(Act: any)
	local Wandmaker = J.Wandmaker
	local wm = findMob(function(m: any): boolean
		return Class.isA(m, Wandmaker)
	end)
	if wm == nil then
		return
	end
	I.log("the Wandmaker's quest")
	talk(Act, wm)
	local hero = J.Dungeon.hero
	local kinds = { J.CorpseDust, J.Embers, J.Rotberry.Seed }
	local function held(): any
		for _, k in kinds do
			local it = hero.belongings:getItem(k)
			if it ~= nil then
				return it
			end
		end
		return nil
	end
	-- the rot heart and the newborn elemental guard the seed and the embers
	local guard = findMob(function(m: any): boolean
		return named(m, "RotHeart") or named(m, "NewbornFireElemental")
	end)
	if guard ~= nil then
		kill(Act, guard)
	end
	for _, k in kinds do
		Act.pickUpAll(k)
	end
	wm = findMob(function(m: any): boolean
		return Class.isA(m, Wandmaker)
	end)
	if wm == nil then
		return
	end
	if held() ~= nil then
		talk(Act, wm)
		I.check(held() == nil, "the Wandmaker took the quest item")
		return
	end
	-- the quest's kind is private to Wandmaker: each item offered in turn until one is taken
	I.note("the Wandmaker's quest item not found headless: offered in turn")
	for _, k in kinds do
		local it = Class.make(k)
		if not it:collect() then
			continue
		end
		talk(Act, wm)
		if hero.belongings:getItem(k) == nil then
			return
		end
		it:detachAll(hero.belongings.backpack)
	end
	I.finding("check", "the Wandmaker took none of the three quest items")
end

-- the Blacksmith: the quest taken (the pickaxe), the mine entered by its transition, a few dark
-- gold veins mined, its boss fought, the mine left by its transition, the smith asked again
function M.blacksmith(Act: any, ctx: any)
	local Blacksmith = J.Blacksmith
	local smith = findMob(function(m: any): boolean
		return Class.isA(m, Blacksmith)
	end)
	if smith == nil or Blacksmith.Quest.completed() then
		return
	end
	I.log("the Blacksmith's quest")
	talk(Act, smith)
	local Type = J.LevelTransition.Type
	if not I.check(takeTransition(Act, ctx, Type.BRANCH_EXIT), "the mine was entered") then
		return
	end
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	I.log(
		string.format(
			"in the mine: %s, %d mobs",
			Class.simpleName(Class.of(Dungeon.level) :: any),
			Dungeon.level.mobs:size()
		)
	)
	local l = Dungeon.level
	local veins = 0
	for c = 0, l:length() - 1 do
		if veins >= 3 or not I.inGame() then
			break
		end
		if l.map[c] == Terrain.WALL_DECO and l:distance(c, Dungeon.hero.pos) <= 12 then
			for _, d in J.PathFinder.NEIGHBOURS4 do
				local n = c + d
				if n >= 0 and n < l:length() and l.passable[n] and J.Actor.findChar(n) == nil then
					I.putHero(n)
					I.settle()
					I.clickCell(c)
					Act.handleWindows()
					veins += 1
					break
				end
			end
		end
	end
	local gold = Dungeon.hero.belongings:getItem(J.DarkGold)
	I.log("mined " .. veins .. " veins, dark gold " .. (if gold == nil then 0 else gold:quantity()))
	for _ = 1, 3 do
		-- the quest's boss (the crystal guardians only fall asleep, so they are left)
		local boss = findMob(function(m: any): boolean
			return named(m, "CrystalSpire") or named(m, "GnollGeomancer") or named(m, "FungalCore")
		end)
		if boss == nil then
			break
		end
		kill(Act, boss)
	end
	Act.useItems(2)
	I.check(takeTransition(Act, ctx, Type.BRANCH_ENTRANCE), "the mine was left")
	I.check(Dungeon.branch == 0, "back on the main floor")
	smith = findMob(function(m: any): boolean
		return Class.isA(m, Blacksmith)
	end)
	if smith ~= nil then
		talk(Act, smith)
	end
	I.log(
		"smith quest given "
			.. tostring(Blacksmith.Quest.given())
			.. ", completed "
			.. tostring(Blacksmith.Quest.completed())
	)
end

-- the Imp: the quest taken, the vault entered by its transition, a few turns there, the vault
-- left with the escape crystal it gives
function M.imp(Act: any, ctx: any)
	local Imp = J.Imp
	local imp = findMob(function(m: any): boolean
		return Class.isA(m, Imp)
	end)
	if imp == nil or Imp.Quest.isOld() then
		return
	end
	I.log("the Imp's quest")
	talk(Act, imp)
	if not I.check(Imp.Quest.given(), "the Imp gave its quest") then
		return
	end
	local Type = J.LevelTransition.Type
	if not I.check(takeTransition(Act, ctx, Type.BRANCH_EXIT), "the vault was entered") then
		return
	end
	local Dungeon = J.Dungeon
	I.log(
		string.format(
			"in the vault: %s, %d mobs",
			Class.simpleName(Class.of(Dungeon.level) :: any),
			Dungeon.level.mobs:size()
		)
	)
	I.walkToward(Dungeon.level:exit(), function(): boolean
		return false
	end, 6, true)
	-- the crystal lets the hero go only with some score: the vault's dwarf tokens, 100 each
	Act.pickUpAll(J.DwarfToken)
	local tokens = Dungeon.hero.belongings:getItem(J.DwarfToken)
	I.log("dwarf tokens " .. (if tokens == nil then 0 else tokens:quantity()))
	local crystal = Dungeon.hero.belongings:getItem(J.EscapeCrystal)
	if not I.check(crystal ~= nil, "the hero holds the escape crystal") then
		return
	end
	crystal:execute(Dungeon.hero, J.EscapeCrystal.AC_USE)
	C.frame()
	Act.handleWindows()
	if not I.inGame() then
		ctx.waitGame(2000)
	end
	I.check(Dungeon.branch == 0, "the crystal took the hero out of the vault")
	I.log("imp quest completed " .. tostring(Imp.Quest.isCompleted()))
end

-- a shop: the first item for sale bought (the heap tapped, WndTradeItem's buy), one item sold to
-- the shopkeeper (its options, the bag, WndTradeItem's sell)
function M.shop(Act: any)
	local Dungeon, Heap = J.Dungeon, J.Heap
	local keeper = findMob(function(m: any): boolean
		return Class.isA(m, J.Shopkeeper)
	end)
	if keeper == nil then
		return
	end
	I.log("a shop")
	Dungeon.gold += 3000
	local forSale = {}
	for _, hp in Dungeon.level.heaps:valueList() do
		if hp.type == Heap.Type.FOR_SALE then
			table.insert(forSale, hp)
		end
	end
	local gold = Dungeon.gold
	for i = 1, math.min(3, #forSale) do
		local heap = forSale[i]
		I.putHero(heap.pos)
		I.settle()
		I.clickCell(heap.pos)
		C.frame()
		Act.handleWindows()
		if Dungeon.gold < gold then
			break
		end
	end
	if #forSale > 0 then
		I.check(Dungeon.gold < gold, "an item was bought (" .. #forSale .. " for sale)")
	end
	keeper = findMob(function(m: any): boolean
		return Class.isA(m, J.Shopkeeper)
	end)
	if keeper ~= nil then
		local before = Dungeon.gold
		if nextTo(keeper) then
			I.clickCell(keeper.pos)
			C.frame()
			Act.handleWindows({ bagPicks = 1 })
		end
		I.log("selling: gold " .. before .. " -> " .. Dungeon.gold)
	end
end

-- an alchemy pot: three seeds brewed. The pot tapped opens AlchemyScene; the seeds go in as its
-- quick-craft fills the slots (populate), its first combine button is tapped, the back key leaves
function M.alchemy(_Act: any, ctx: any)
	local Dungeon, Terrain, Generator = J.Dungeon, J.Terrain, J.Generator
	local l = Dungeon.level
	local pot = -1
	for c = 0, l:length() - 1 do
		if l.map[c] == Terrain.ALCHEMY then
			pot = c
			break
		end
	end
	if pot == -1 then
		return
	end
	I.log("an alchemy pot")
	local hero = Dungeon.hero
	local seeds = Class.make(J.ArrayList)
	for _ = 1, 3 do
		-- what to find goes in as copies, as the scene's own lastIngredients do (getAllSimilar
		-- skips the very item it is given)
		local s = Generator.randomUsingDefaults(Generator.Category.SEED)
		local copy = s:duplicate()
		if s:collect() then
			seeds:add(copy)
		end
	end
	for _, d in J.PathFinder.NEIGHBOURS8 do
		local n = pot + d
		if l.passable[n] and J.Actor.findChar(n) == nil then
			I.putHero(n)
			I.settle()
			break
		end
	end
	I.clickCell(pot)
	for _ = 1, 300 do
		if C.sceneName() == "AlchemyScene" and not J.Game.switchingScene() then
			break
		end
		C.frame()
	end
	if not I.check(C.sceneName() == "AlchemyScene", "the pot opened AlchemyScene, on " .. C.sceneName()) then
		if not I.inGame() then
			ctx.waitGame(1500)
		end
		return
	end
	local scene = J.Game.scene()
	local AlchemyScene = J.AlchemyScene
	scene:populate(seeds, hero.belongings)
	C.frame()
	local button = C.find(AlchemyScene.combines[0], function(g: any): boolean
		return Class.isA(g, J.RedButton) and g.active
	end)
	local potions = hero.belongings:getAllItems(J.Potion):size()
	local inputs = {}
	for i = 0, AlchemyScene.inputs.length - 1 do
		local it = AlchemyScene.inputs[i]:item()
		table.insert(inputs, if it == nil then "-" else it:name())
	end
	local recipes = J.Recipe.findRecipes(scene:filterInput(J.Item)):size()
	if
		I.check(
			button ~= nil,
			string.format(
				"a recipe for three seeds: inputs %s, %d recipes, %d seeds collected",
				table.concat(inputs, ","),
				recipes,
				seeds:size()
			)
		)
	then
		C.click(button)
		for _ = 1, 30 do
			C.frame()
		end
		local after = hero.belongings:getAllItems(J.Potion):size()
		I.log("brewed: potions " .. potions .. " -> " .. after)
	end
	C.key("Escape")
	ctx.waitGame(1500)
end

-- everything special on the floor
function M.run(Act: any, ctx: any)
	local steps = { M.ghost, M.wandmaker, M.shop, M.alchemy }
	for _, step in steps do
		if not I.inGame() then
			return
		end
		step(Act, ctx)
	end
	if I.inGame() then
		M.blacksmith(Act, ctx)
	end
	if I.inGame() then
		M.imp(Act, ctx)
	end
end

return M
