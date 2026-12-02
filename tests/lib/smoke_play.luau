-- One floor of the smoke run (tests/lib/smoke_run.luau): the checks on arrival, the hero's turns,
-- the items, the quest givers, the save round trip, the boss and the way down.
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local C = require("./smoke_client")
local I = C.internal
local Act = require("./smoke_act")

local M = {}

local BOSS_FLOORS = { [5] = true, [10] = true, [15] = true, [20] = true, [25] = true }

-- the level class each floor of the main branch is made of (Dungeon.newLevel)
local function levelClassFor(depth: number): string
	if depth <= 4 then
		return "SewerLevel"
	elseif depth == 5 then
		return "SewerBossLevel"
	elseif depth <= 9 then
		return "PrisonLevel"
	elseif depth == 10 then
		return "PrisonBossLevel"
	elseif depth <= 14 then
		return "CavesLevel"
	elseif depth == 15 then
		return "CavesBossLevel"
	elseif depth <= 19 then
		return "CityLevel"
	elseif depth == 20 then
		return "CityBossLevel"
	elseif depth == 21 then
		return "LastShopLevel"
	elseif depth <= 24 then
		return "HallsLevel"
	elseif depth == 25 then
		return "HallsBossLevel"
	end
	return "LastLevel"
end

-- what a floor is on arrival: built and painted, the hero on it, its mobs
local function checkLevel()
	local Dungeon = J.Dungeon
	local l = Dungeon.level
	local depth = Dungeon.depth
	if Dungeon.branch == 0 then
		local want = levelClassFor(depth)
		-- floor 21 is a HallsLevel unless the shop is there (LastShopLevel)
		local got = Class.simpleName(Class.of(l) :: any)
		I.check(got == want or (depth == 21 and got == "HallsLevel"), "level class " .. got .. ", expected " .. want)
	end
	I.check(l.map ~= nil and l.map.length == l:length() and l:length() == l:width() * l:height(), "the map is built")
	local passable, walls = 0, 0
	for c = 0, l:length() - 1 do
		if l.passable[c] then
			passable += 1
		end
		if l.solid[c] then
			walls += 1
		end
	end
	I.check(passable > 0 and walls > 0, "the map is painted")
	I.check(l.passable[Dungeon.hero.pos] or l.avoid[Dungeon.hero.pos], "the hero stands on a passable cell")
	local mobs = l.mobs:size()
	if Class.isA(l, J.RegularLevel) and Dungeon.branch == 0 and depth ~= 21 then
		I.check(mobs > 0, "mobs spawned")
	end
	local names = {}
	for _, m in l.mobs do
		local n = Class.simpleName(Class.of(m) :: any)
		names[n] = (names[n] or 0) + 1
	end
	local list = {}
	for n, k in names do
		table.insert(list, n .. "x" .. k)
	end
	table.sort(list)
	I.log("mobs: " .. table.concat(list, " "))
	local scene = J.Game.scene()
	I.check(scene.tiles ~= nil or scene.terrain ~= nil, "the scene has its tiles")
	I.log(
		string.format(
			"arrived: %s, %d mobs, %d heaps, hero cell %d lvl %d HP %d/%d, %d items, %d gold",
			Class.simpleName(Class.of(l) :: any),
			mobs,
			l.heaps.size,
			Dungeon.hero.pos,
			Dungeon.hero.lvl,
			Dungeon.hero.HP,
			Dungeon.hero.HT,
			Dungeon.hero.belongings.backpack.items:size(),
			Dungeon.gold
		)
	)
end

-- the hero brought to the level a player has on this floor, and healed
local function strengthen()
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero
	local target = math.min(30, Dungeon.depth + 1)
	local n = 0
	while hero.lvl < target and n < 40 do
		hero:earnExp(hero:maxExp() - hero.exp, J.Hero)
		n += 1
	end
	I.settle()
	Act.handleWindows()
	Act.spendTalents()
	I.heal()
end

-- the save and the load: Dungeon.saveAll, the files through the server to a new client, then
-- InterlevelScene's CONTINUE as WndGameInProgress starts it after a relaunch
local function roundTrip(ctx: any)
	local Dungeon, GamesInProgress = J.Dungeon, J.GamesInProgress
	local hero = Dungeon.hero
	local before = {
		depth = Dungeon.depth,
		branch = Dungeon.branch,
		pos = hero.pos,
		HP = hero.HP,
		HT = hero.HT,
		lvl = hero.lvl,
		items = hero.belongings.backpack.items:size(),
		gold = Dungeon.gold,
		mobs = Dungeon.level.mobs:size(),
		heaps = Dungeon.level.heaps.size,
	}
	Dungeon.saveAll()
	-- the game folder's size: the server takes a file up to SaveFormat.MAX_FILE and a group up to
	-- MAX_GROUP
	local FileUtils = J.FileUtils
	local folder = GamesInProgress.gameFolder(1)
	local bytes, biggest = 0, 0
	for _, name in FileUtils.filesInDir(folder) do
		local n = #(ctx.files:read(folder .. "/" .. name) or "")
		bytes += n
		biggest = math.max(biggest, n)
	end
	I.log(string.format("saved: %d bytes in the game folder, the biggest file %d", bytes, biggest))
	assert(ctx.files:push(), "pushed")
	ctx.svc:release(111)
	ctx.svc = I.server(ctx.store)
	ctx.files = I.clientFiles(ctx.svc)
	GamesInProgress.setUnknown(1)
	local info = GamesInProgress.check(1)
	I.check(info ~= nil and info.depth == before.depth, "the saved game is listed at its floor")

	GamesInProgress.curSlot = 1
	Dungeon.hero = nil
	J.ActionIndicator.clearAction()
	J.InterlevelScene.mode = J.InterlevelScene.Mode.CONTINUE
	J.Game.switchScene(J.InterlevelScene)
	if not ctx.waitGame(1500) then
		local files = {}
		for _, name in FileUtils.filesInDir(folder) do
			table.insert(files, name)
		end
		table.sort(files)
		GamesInProgress.setUnknown(1)
		local again = GamesInProgress.check(1)
		error(
			string.format(
				"the game did not come back from its save of floor %d: on %s, depth %s, hero %s, level %s; "
					.. "the slot now says depth %s; files %s",
				before.depth,
				C.sceneName(),
				tostring(Dungeon.depth),
				tostring(Dungeon.hero ~= nil),
				tostring(Dungeon.level ~= nil),
				if again == nil then "none" else tostring(again.depth),
				table.concat(files, ",")
			),
			0
		)
	end
	hero = Dungeon.hero
	local after = {
		depth = Dungeon.depth,
		branch = Dungeon.branch,
		pos = hero.pos,
		HP = hero.HP,
		HT = hero.HT,
		lvl = hero.lvl,
		items = hero.belongings.backpack.items:size(),
		gold = Dungeon.gold,
		mobs = Dungeon.level.mobs:size(),
		heaps = Dungeon.level.heaps.size,
	}
	for k, v in before do
		I.check(after[k] == v, "after the load " .. k .. " is " .. tostring(after[k]) .. ", was " .. tostring(v))
	end
end

-- the exit taken as stairs are: the hero on it, the cell tapped
local function descend(ctx: any): boolean
	local Dungeon = J.Dungeon
	local from = Dungeon.depth
	local exit = Dungeon.level:exit()
	if exit == nil or exit < 0 then
		I.finding("check", "no exit on the floor")
		return false
	end
	Act.handleWindows()
	if Dungeon.level.map[exit] == J.Terrain.LOCKED_EXIT then
		-- a boss floor: the key the boss dropped, picked up, opens the exit
		Act.pickUpAll(J.WornKey)
		for _ = 1, 3 do
			if Dungeon.level.map[exit] ~= J.Terrain.LOCKED_EXIT or not I.inGame() then
				break
			end
			I.putHero(exit)
			I.settle()
			I.clickCell(exit)
			Act.handleWindows()
		end
		I.check(
			Dungeon.level.map[exit] ~= J.Terrain.LOCKED_EXIT,
			"the boss's key opened the exit (keys " .. J.Notes.keyCount(Class.make(J.WornKey, Dungeon.depth)) .. ")"
		)
	end
	-- a mob standing on the exit is fought off it
	for _ = 1, 6 do
		local m = J.Actor.findChar(exit)
		if m == nil or m == Dungeon.hero or not I.inGame() then
			break
		end
		if Dungeon.level:adjacent(m.pos, Dungeon.hero.pos) and m.alignment == J.Char.Alignment.ENEMY then
			I.clickCell(m.pos)
		end
		if m:isAlive() and m.pos == exit then
			m:damage(m.HT, Dungeon.hero)
		end
		Act.wait()
	end
	I.putHero(exit)
	I.settle()
	for _ = 1, 4 do
		if not I.inGame() then
			break
		end
		Act.handleWindows()
		if Dungeon.hero.pos ~= exit then
			I.putHero(exit)
		end
		I.clickCell(exit)
	end
	if C.sceneName() ~= "InterlevelScene" and I.inGame() then
		local at = J.Actor.findChar(exit)
		local ws = {}
		for _, w in I.windows() do
			table.insert(ws, Class.simpleName(Class.of(w) :: any))
		end
		I.finding(
			"check",
			string.format(
				"tapping the exit did not leave the floor: locked %s, hero at %d, exit %d, on it %s, ready %s, windows %s",
				tostring(Dungeon.level.locked),
				Dungeon.hero.pos,
				exit,
				if at == nil then "nothing" else Class.simpleName(Class.of(at) :: any),
				tostring(Dungeon.hero._ready),
				table.concat(ws, ",")
			)
		)
		return false
	end
	if not ctx.waitGame(2000) then
		return false
	end
	return I.check(Dungeon.depth == from + 1, "went down from " .. from .. " to " .. Dungeon.depth)
end

function M.start(ctx: any)
	local hero = J.Dungeon.hero
	-- the test's means to survive: a large HTBoost (a field the original saves and updateHT adds)
	hero.HTBoost = 3000
	hero:updateHT(true)
	I.heal()
	Act.seed(ctx.rng)
end

-- one floor; false when the run cannot go on
function M.floor(ctx: any): boolean
	local Dungeon = J.Dungeon
	local depth = Dungeon.depth
	local t0 = os.clock()
	checkLevel()
	strengthen()

	if BOSS_FLOORS[depth] then
		Act.boss(ctx)
		if not I.inGame() and not ctx.waitGame(1500) then
			return false
		end
		Act.bossPrizes()
	end
	Act.specials(ctx)
	if not I.inGame() and not ctx.waitGame(1500) then
		return false
	end
	Act.gifts(depth)
	Act.useItems(ctx.itemsPerFloor)
	Act.walkAndSearch()
	if not Dungeon.hero:isAlive() then
		I.finding("death", "the hero died")
		return false
	end
	roundTrip(ctx)

	if depth == 26 then
		Act.amulet(ctx)
		ctx.finished = true
		return false
	end
	if depth >= ctx.lastFloor then
		ctx.finished = true
		return false
	end
	I.log(string.format("floor done in %.1f s", os.clock() - t0))
	return descend(ctx)
end

return M
