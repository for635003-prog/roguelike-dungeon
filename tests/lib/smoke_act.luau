-- What the hero does on a floor of the smoke run (tests/lib/smoke_play.luau): windows answered,
-- items used, the walk and the search, the quest givers, the boss, the Amulet.
local L = require("./load")
local J = L.shared("J")
local Class = J.Class
local C = require("./smoke_client")
local I = C.internal

local M = {}

-- the run's own generator (an LCG): which items to use; never the game's generators' draws
local state = 1
function M.seed(s: number)
	state = s
end
local function pick(n: number): number
	state = (state * 1103515245 + 12345) % 2147483648
	return state % n + 1
end

local function toolbar(): any
	return J.Game.scene().toolbar
end

-- a turn waited, by the toolbar's wait button
function M.wait()
	if I.inGame() and J.Dungeon.hero._ready then
		C.click(toolbar().btnWait)
		I.settle()
		I.heal()
	end
end

-- the first active button of a window (WndOptions' first option, a quest reward, a choice)
local function firstButton(w: any): any
	return C.find(w, function(g: any): boolean
		return Class.isA(g, J.StyledButton) and g.active and g.visible
	end)
end

-- every open window answered as a player who says yes: a bag that asks for an item gets the
-- first item it takes, a window of options its first option, anything else is closed with the
-- back key (or hidden when it ignores that)
-- an item button of a quest window (WndSadGhost, WndWandmaker, WndImp...): the reward to look at
local function firstItemButton(w: any): any
	return C.find(w, function(g: any): boolean
		return Class.isA(g, J.ItemButton) and g.active and g.visible
	end)
end

-- opts.bagPicks: how many items a bag that asks for one may be given before it is closed (a shop
-- asks again after each sale)
function M.handleWindows(opts: any?): number
	local n = 0
	local bagPicks = if opts ~= nil and opts.bagPicks ~= nil then opts.bagPicks else 3
	local seen = {}
	for _ = 1, 16 do
		if not I.inGame() then
			break
		end
		local ws = I.windows()
		if #ws == 0 then
			break
		end
		local w = ws[#ws]
		n += 1
		local name = Class.simpleName(Class.of(w) :: any)
		table.insert(seen, name)
		I.log("window " .. name)
		if Class.isA(w, J.WndBag) and w.selector ~= nil and bagPicks > 0 then
			bagPicks -= 1
			local sel = w.selector
			local slot = C.find(w, function(g: any): boolean
				if not Class.isA(g, J.InventorySlot) or not g.active then
					return false
				end
				local it = g:item()
				return it ~= nil and Class.isA(it, J.Item) and sel:itemSelectable(it)
			end)
			if slot ~= nil then
				C.click(slot)
			else
				C.key("Escape")
			end
		elseif name == "WndSadGhost" or name == "WndWandmaker" then
			local b = firstItemButton(w) or firstButton(w)
			if b ~= nil then
				C.click(b)
			else
				C.key("Escape")
			end
		elseif
			Class.isA(w, J.WndOptions)
			or string.find(name, "RewardWindow") ~= nil
			or name == "WndImp"
			or name == "WndChooseSubclass"
			or name == "WndChooseAbility"
			or name == "WndTradeItem"
			or name == "WndBlacksmith"
		then
			local b = firstButton(w)
			if b ~= nil then
				C.click(b)
			else
				C.key("Escape")
			end
		else
			C.key("Escape")
		end
		-- a window that is still on top ignored the answer and is hidden; one under a new window
		-- (WndChooseSubclass under its WndOptions) waits for that one
		C.frame()
		local now = I.windows()
		if w.parent ~= nil and w.alive and now[#now] == w then
			w:hide()
			C.frame()
		end
		I.settle()
	end
	if n >= 16 then
		I.finding("budget", "windows kept opening: " .. table.concat(seen, ", "))
	end
	return n
end

-- a cell selector waiting for a cell (a zap, a throw, a spell): the nearest enemy in view, else a
-- free cell three away, tapped
local function answerCellSelector(): boolean
	local GameScene = J.GameScene
	local cs = GameScene.cellSelector()
	if cs == nil or cs.listener == nil or cs.listener == GameScene.defaultCellListener() then
		return false
	end
	local Dungeon = J.Dungeon
	local target = -1
	local enemy = I.visibleEnemy()
	if enemy ~= nil then
		target = enemy.pos
	else
		local l = Dungeon.level
		for d = 3, 1, -1 do
			for c = 0, l:length() - 1 do
				if l:distance(c, Dungeon.hero.pos) == d and l.passable[c] and l.heroFOV[c] then
					target = c
					break
				end
			end
			if target ~= -1 then
				break
			end
		end
	end
	if target == -1 then
		GameScene.cancelCellSelector()
		return true
	end
	I.clickCell(target)
	return true
end

-- items that take the run off its floor (to the region's start, home), left in the bag
local FLOOR_CHANGERS = {
	ScrollOfPassage = true,
	BeaconOfReturning = true,
	LloydsBeacon = true,
}
local SKIP = { DROP = true, UNEQUIP = true }

-- what is thrown on purpose: missiles, potions, stones, bombs; the rest only by its own action
local function throwable(item: any): boolean
	return Class.isA(item, J.MissileWeapon)
		or Class.isA(item, J.Potion)
		or Class.isA(item, J.Runestone)
		or Class.isA(item, J.Bomb)
end

local function actionFor(item: any, hero: any): string?
	local actions = item:actions(hero)
	local list = {}
	for _, a in actions do
		if not SKIP[a] and (a ~= J.Item.AC_THROW or throwable(item)) then
			table.insert(list, a)
		end
	end
	if #list == 0 then
		return nil
	end
	local def = item:defaultAction()
	if def ~= nil and table.find(list, def) and pick(3) ~= 1 then
		return def
	end
	return list[pick(#list)]
end

-- a few items of the bag used, as WndUseItem uses them (Item.execute)
function M.useItems(count: number)
	local Dungeon = J.Dungeon
	for _ = 1, count do
		if not I.inGame() then
			return
		end
		local hero = Dungeon.hero
		if not hero._ready or not hero:isAlive() then
			I.settle()
		end
		local items = {}
		for _, it in hero.belongings do
			local name = Class.simpleName(Class.of(it) :: any)
			if not FLOOR_CHANGERS[name] and not Class.isA(it, J.Amulet) and not Class.isA(it, J.Bag) then
				table.insert(items, it)
			end
		end
		if #items == 0 then
			return
		end
		local it = items[pick(#items)]
		local action = actionFor(it, hero)
		if action == nil then
			continue
		end
		I.log("uses " .. it:name() .. ": " .. action)
		it:execute(hero, action)
		C.frame()
		for _ = 1, 3 do
			local answered = answerCellSelector()
			local n = M.handleWindows()
			if not answered and n == 0 then
				break
			end
		end
		I.settle()
		I.heal()
		if J.GameScene.cancelCellSelector() then
			C.frame()
		end
	end
end

-- what a floor drops, given: a few Generator.random items, collected as a pickup collects them
function M.gifts(depth: number)
	local Dungeon = J.Dungeon
	local n = if depth % 5 == 0 then 2 else 3
	for _ = 1, n do
		local it = J.Generator.random()
		if it ~= nil and not it:collect() then
			Dungeon.level:drop(it, Dungeon.hero.pos)
		end
	end
	Dungeon.gold += 200
end

-- a short walk toward the exit and a search, as the toolbar does them
function M.walkAndSearch()
	local Dungeon = J.Dungeon
	local exit = Dungeon.level:exit()
	if exit ~= nil and exit >= 0 then
		I.walkToward(exit, function(): boolean
			return Dungeon.level:distance(Dungeon.hero.pos, exit) <= 1 or not I.inGame()
		end, 8, true)
	end
	M.handleWindows()
	if I.inGame() and Dungeon.hero._ready then
		C.click(toolbar().btnSearch)
		C.click(toolbar().btnSearch)
		I.settle()
	end
	M.wait()
end

-- every heap holding an item of the class picked up: the hero put on it, the cell tapped
function M.pickUpAll(cls: any): number
	local Dungeon = J.Dungeon
	local cells = {}
	for _, hp in Dungeon.level.heaps:valueList() do
		for _, it in hp.items do
			if Class.isA(it, cls) then
				table.insert(cells, hp.pos)
				break
			end
		end
	end
	-- a tap takes the top item of a heap: tapped again while the item is still under others
	local function holds(cell: number): boolean
		local hp = Dungeon.level.heaps:get(cell)
		if hp == nil then
			return false
		end
		for _, it in hp.items do
			if Class.isA(it, cls) then
				return true
			end
		end
		return false
	end
	for _, cell in cells do
		I.putHero(cell)
		I.settle()
		for _ = 1, 8 do
			if not holds(cell) or not I.inGame() then
				break
			end
			I.clickCell(cell)
			M.handleWindows()
		end
	end
	return #cells
end

-- the quest givers, shops and specials on the floor (smoke_quests.luau)
function M.specials(ctx: any)
	require("./smoke_quests").run(M, ctx)
end

-- the talent points spent as TalentButton spends them (Hero.upgradeTalent), on talents picked
-- by the run's generator
function M.spendTalents()
	local hero = J.Dungeon.hero
	for tier = 1, J.Talent.MAX_TALENT_TIERS do
		if tier > hero.talents:size() then
			break
		end
		for _ = 1, 12 do
			if hero:talentPointsAvailable(tier) <= 0 then
				break
			end
			local open = {}
			for _, t in hero.talents:get(tier - 1):keySet() do
				if hero:pointsInTalent(t) < t:maxPoints() then
					table.insert(open, t)
				end
			end
			if #open == 0 then
				break
			end
			local t = open[pick(#open)]
			I.log("talent " .. t:name())
			hero:upgradeTalent(t)
			C.frame()
		end
	end
	M.handleWindows()
end

-- a boss's prize (Tengu's mask, the King's crown) picked up and put on: the subclass and the
-- armor ability chosen in their windows
function M.bossPrizes()
	local hero = J.Dungeon.hero
	for _, cls in { J.TengusMask, J.KingsCrown } do
		local n = M.pickUpAll(cls)
		if n > 0 then
			I.log("picked up the boss's " .. Class.simpleName(cls) .. " from " .. n .. " heap(s)")
		end
		local it = hero.belongings:getItem(cls)
		if it ~= nil then
			I.log("puts on " .. it:name())
			it:execute(hero, it:defaultAction())
			C.frame()
			M.handleWindows()
		end
	end
	I.log(
		"subclass "
			.. hero.subClass:name()
			.. ", ability "
			.. (if hero.armorAbility == nil then "none" else hero.armorAbility:name())
	)
end

-- the boss of the floor (smoke_boss.luau)
function M.boss(_ctx: any)
	require("./smoke_boss").fight(M)
end

-- floor 26: the Amulet picked up, AmuletScene's exit: the game won
function M.amulet(ctx: any)
	local Dungeon = J.Dungeon
	local cell = -1
	for _, hp in Dungeon.level.heaps:valueList() do
		for _, it in hp.items do
			if Class.isA(it, J.Amulet) then
				cell = hp.pos
			end
		end
	end
	if not I.check(cell ~= -1, "the Amulet lies on floor 26") then
		return
	end
	-- room in a full bag: a few things dropped, as a player drops them (the DROP action)
	local hero = Dungeon.hero
	local dropped = 0
	for _, it in hero.belongings.backpack.items:toArray() do
		if dropped >= 3 then
			break
		end
		if not Class.isA(it, J.Bag) and not it:isEquipped(hero) then
			it:execute(hero, J.Item.AC_DROP)
			I.settle()
			dropped += 1
		end
	end
	I.walkToward(cell, function(): boolean
		return Dungeon.level:adjacent(Dungeon.hero.pos, cell)
	end, 30)
	if not Dungeon.level:adjacent(Dungeon.hero.pos, cell) then
		I.putHero(cell)
		I.settle()
	end
	if Dungeon.hero.pos ~= cell then
		I.clickCell(cell)
	end
	for _ = 1, 600 do
		if C.sceneName() == "AmuletScene" and not J.Game.switchingScene() then
			break
		end
		C.frame()
	end
	if not I.check(C.sceneName() == "AmuletScene", "the Amulet's scene, on " .. C.sceneName()) then
		return
	end
	ctx.record.amulet = true
	I.log("the Amulet is picked up")
	C.click(J.Game.scene().btnExit)
	for _ = 1, 900 do
		if C.sceneName() == "RankingsScene" and not J.Game.switchingScene() then
			break
		end
		C.frame()
	end
	if I.check(C.sceneName() == "RankingsScene", "the rankings after the win, on " .. C.sceneName()) then
		ctx.record.won = true
		I.log("the game is won")
	end
end

return M
