-- The revive for Robux (docs/DECISIONS.md D9; src/shared/Revive.luau, src/shared/Products.luau,
-- src/client/Platform/RobuxRevive.luau, src/server/ReviveService.luau).
--
-- - Prices: the n-th revive is sold by step n's product, the last step's past it; the price is the
--   one Roblox reports (GetProductInfo's PriceInRobux), never one written in the game; no product
--   or no price, no offer.
-- - Receipts: one credit per PurchaseId, however often Roblox sends the receipt and on whichever
--   server; nothing granted when the credit could not be stored or the product is not a revive.
-- - The game, headless, as tests/lib/smoke_client.luau drives the client: a rat kills the hero in
--   the actor loop. With a revive on sale the death waits (the run kept, the rankings not written,
--   the game over screen with the Revive button); declined, it ends exactly as the same death ends
--   with no revive on sale; bought, the hero rises at full health with every item, and the run goes
--   on with the next step's price; left waiting, it comes back after a reload.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local C = require("../lib/smoke_client")
local I = C.internal
local Input = L.client("Platform/Input")
local ReviveService = L.server("ReviveService")
local RobuxRevive = L.client("Platform/RobuxRevive")
local Products = L.shared("Products")
local serde = require("@lune/serde")

local spec = {}

local function check(c: any, msg: string)
	if not c then
		error(msg, 2)
	end
end

local function eq(a: any, b: any, msg: string)
	if a ~= b then
		error(msg .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

-- product ids 1001..1010 for steps 1..10 while fn runs (or 0 for every step: products not made)
local function withIds(fn: () -> (), none: boolean?)
	local saved = table.clone(Products.REVIVE)
	for n = 1, Products.STEPS do
		Products.REVIVE[n] = if none then 0 else 1000 + n
	end
	local ok, err = pcall(fn)
	for n = 1, Products.STEPS do
		Products.REVIVE[n] = saved[n]
	end
	J.Revive.platform = nil
	if not ok then
		error(err, 0)
	end
end

-- ---------- prices ----------

function spec.a_revive_step_picks_its_product_and_the_last_one_after_it()
	for n = 1, Products.STEPS do
		check(Products.REVIVE[n] > 0, "step " .. n .. "'s product is made")
		eq(Products.startPrice(n), 25 * n, "step " .. n .. " starts at 25 R$ a step")
	end
	withIds(function()
		eq(Products.reviveProduct(1), 0, "no product, no id")
	end, true)
	withIds(function()
		eq(Products.reviveStep(1), 1, "first revive")
		eq(Products.reviveStep(10), 10, "tenth revive")
		eq(Products.reviveStep(11), 10, "past the last step")
		eq(Products.reviveStep(40), 10, "far past the last step")
		eq(Products.reviveProduct(3), 1003, "third revive's product")
		eq(Products.reviveProduct(12), 1010, "twelfth revive: the last step's product")
		check(Products.isRevive(1005) and Products.isRevive(1010), "revive products")
		check(not Products.isRevive(0) and not Products.isRevive(999) and not Products.isRevive("1001"), "not ours")
	end)
end

-- a MarketplaceService that reports price 30 * id - 30000 (1001 -> 30, 1002 -> 60, ...)
local function fakeMarket(): any
	local m = { infos = {}, calls = 0, failing = false, prompts = {} }
	function m:GetProductInfo(id: number, infoType: any): any
		assert(infoType == "Product", "asked as a developer product")
		m.calls += 1
		if m.failing then
			error("HTTP 429 (Too Many Requests)", 0)
		end
		return m.infos[id] or { PriceInRobux = 30 * id - 30000, IsForSale = true }
	end
	m.handlers = {}
	m.PromptProductPurchaseFinished = {
		Connect = function(_self: any, fn: any): any
			table.insert(m.handlers, fn)
			return {
				Disconnect = function()
					local i = table.find(m.handlers, fn)
					if i then
						table.remove(m.handlers, i)
					end
				end,
			}
		end,
	}
	function m:PromptProductPurchase(_player: any, id: number)
		table.insert(m.prompts, id)
	end
	function m.finish(userId: number, id: number, bought: boolean)
		for _, fn in table.clone(m.handlers) do
			fn(userId, id, bought)
		end
	end
	return m
end

local function robux(market: any, invoke: any): any
	local deferred = {}
	local r = RobuxRevive.new({
		market = market,
		player = { UserId = 7 },
		infoType = "Product",
		invoke = invoke or function(_request: any): any
			return { ok = true, taken = false }
		end,
		defer = function(fn: () -> ())
			table.insert(deferred, fn)
		end,
		spawn = function(fn: any, ...: any)
			local co = coroutine.create(fn)
			local ok, err = coroutine.resume(co, ...)
			assert(ok, err)
		end,
		wait = function(_s: number) end,
		products = Products,
		log = function() end,
	})
	r.deferred = deferred
	-- the prompt's guard never fires here; every other wait is over at once
	r.wait = function(s: number)
		if s >= RobuxRevive.PROMPT_LIMIT then
			coroutine.yield()
		end
	end
	return r
end

local function runDeferred(r: any)
	local list = table.clone(r.deferred)
	table.clear(r.deferred)
	for _, fn in list do
		fn()
	end
end

function spec.b_prices_are_read_from_roblox_and_the_next_step_is_offered()
	local market = fakeMarket()
	-- no product made: nothing read, nothing offered
	local r = robux(market)
	withIds(function()
		r:prefetch()
		eq(market.calls, 0, "no product, no read")
		check(not r:enabled(1) and r:price(1) == nil, "no product, no price")
	end, true)
	withIds(function()
		r:prefetch()
		eq(market.calls, 10, "every step read at the start")
		eq(r:price(1), 30, "step 1's price as Roblox reports it")
		eq(r:price(4), 120, "step 4's price")
		eq(r:price(15), 300, "past the last step: the last step's price")
		check(r:enabled(15), "the last step sells every revive after it")

		-- managed pricing moved a price: the next read shows it
		market.infos[1002] = { PriceInRobux = 49, IsForSale = true }
		r:refresh(2)
		eq(r:price(2), 49, "the price read again")
		-- a failed read keeps the price last read
		market.failing = true
		r:refresh(2)
		eq(r:price(2), 49, "kept through a failed read")
		market.failing = false
		-- taken off sale: no price
		market.infos[1003] = { PriceInRobux = 75, IsForSale = false }
		r:refresh(3)
		eq(r:price(3), nil, "not for sale")

		-- the game asks for the price of its next revive: step = revives in the run + 1
		local Revive = J.Revive
		Revive.reset()
		Revive.platform = r
		eq(Revive.price(), 30, "first revive")
		Revive.count = 1
		eq(Revive.price(), 49, "second revive")
		Revive.count = 2
		eq(Revive.price(), nil, "third revive is off sale: nothing offered")
		Revive.count = 14
		eq(Revive.price(), 300, "fifteenth revive: the last step")
		Revive.reset()
		-- a step whose price was never read is not offered
		local fresh = robux(fakeMarket())
		Revive.platform = fresh
		eq(Revive.price(), nil, "price not read yet")
	end)
end

function spec.c_a_purchase_reports_back_once_its_credit_is_taken()
	withIds(function()
		local market = fakeMarket()
		local credits = 0
		local asked = 0
		local r = robux(market, function(request: any): any
			assert(request.op == "take", "take")
			asked += 1
			if credits > 0 then
				credits -= 1
				return { ok = true, taken = true }
			end
			return { ok = true, taken = false }
		end)
		local results = {}
		local function done(v: boolean)
			table.insert(results, v)
		end

		-- closed without buying
		r:buy(1, done)
		eq(market.prompts[1], 1001, "the first step's product prompted")
		market.finish(7, 1001, false)
		runDeferred(r)
		eq(results[1], false, "not bought")
		eq(#market.handlers, 0, "listener let go")

		-- another player's purchase or another product changes nothing; then bought, and the
		-- receipt's credit comes on the third ask
		r:buy(2, done)
		market.finish(8, 1002, true)
		market.finish(7, 1005, true)
		eq(#results, 1, "not ours")
		local tries = 0
		r.wait = function(s: number)
			if s >= RobuxRevive.PROMPT_LIMIT then
				coroutine.yield()
			end
			tries += 1
			if tries == 2 then
				credits = 1
			end
		end
		market.finish(7, 1002, true)
		runDeferred(r)
		eq(results[2], true, "bought and taken")
		eq(credits, 0, "the credit used")

		-- a credit that never comes ends the wait
		r.wait = function(s: number)
			if s >= RobuxRevive.PROMPT_LIMIT then
				coroutine.yield()
			end
		end
		r:buy(1, done)
		market.finish(7, 1001, true)
		runDeferred(r)
		eq(results[3], false, "no credit after the wait")

		-- a credit bought earlier is taken at the game over screen
		credits = 1
		r:take(done)
		runDeferred(r)
		eq(results[4], true, "the earlier credit")
		r:take(done)
		runDeferred(r)
		eq(results[5], false, "none left")
		check(asked > 0, "the server was asked")
	end)
end

-- ---------- receipts ----------

-- a DataStore with UpdateAsync that keeps values as JSON and fails on demand
local function fakeStore(): any
	local s = { values = {}, updates = 0, failing = 0 }
	function s:UpdateAsync(key: string, transform: any): any
		s.updates += 1
		if s.failing > 0 then
			s.failing -= 1
			error("502: API Services rejected request", 0)
		end
		local old = if s.values[key] ~= nil then serde.decode("json", s.values[key]) else nil
		local new, userIds = transform(old)
		if new ~= nil then
			assert(type(userIds) == "table" and #userIds == 1, "written with the player's id")
			s.values[key] = serde.encode("json", new)
		end
		return new
	end
	function s.credits(userId: number): number
		local v = s.values["r" .. userId]
		return if v == nil then 0 else serde.decode("json", v).credits
	end
	return s
end

function spec.d_a_receipt_grants_one_credit_however_often_it_comes()
	withIds(function()
		local store = fakeStore()
		local svc = ReviveService.new({ store = store, log = function() end })
		local receipt = { PlayerId = 7, ProductId = 1003, PurchaseId = "A1", CurrencySpent = 75 }
		check(svc:processReceipt(receipt), "granted")
		eq(store.credits(7), 1, "one credit")
		check(svc:processReceipt(receipt), "granted again")
		eq(store.credits(7), 1, "the same receipt adds nothing")
		-- the same receipt on another server (the player left before it was granted here)
		local other = ReviveService.new({ store = store, log = function() end })
		check(other:processReceipt(receipt), "granted on another server")
		eq(store.credits(7), 1, "still one credit")

		-- another purchase
		check(svc:processReceipt({ PlayerId = 7, ProductId = 1010, PurchaseId = "A2" }), "second purchase")
		eq(store.credits(7), 2, "two credits")
		-- not a revive, or a broken receipt: not processed, nothing granted
		check(not svc:processReceipt({ PlayerId = 7, ProductId = 555, PurchaseId = "B1" }), "not ours")
		check(not svc:processReceipt({ PlayerId = 7, ProductId = 1001 }), "no purchase id")
		eq(store.credits(7), 2, "unchanged")

		-- the DataStore down: NotProcessedYet, and the receipt counts once when Roblox sends it again
		store.failing = ReviveService.RETRIES
		local next = { PlayerId = 9, ProductId = 1001, PurchaseId = "C1" }
		check(not svc:processReceipt(next), "not stored, not granted")
		eq(store.credits(9), 0, "no credit")
		check(svc:processReceipt(next), "stored the next time")
		check(svc:processReceipt(next), "and once only")
		eq(store.credits(9), 1, "one credit")

		-- the credits are taken one by one
		check(svc:take(7), "first credit")
		check(svc:take(7), "second credit")
		check(not svc:take(7), "none left")
		eq(store.credits(7), 0, "all used")
		-- a player known to have none is answered without the DataStore
		local before = store.updates
		check(not svc:take(7), "still none")
		eq(store.updates, before, "no DataStore call")
		-- a receipt makes one known again
		check(svc:processReceipt({ PlayerId = 7, ProductId = 1001, PurchaseId = "A3" }), "third purchase")
		eq(svc:handle(7, { op = "take" }).taken, true, "taken through the remote")
		eq(svc:handle(7, { op = "nope" }).ok, false, "unknown request")

		-- old purchase ids are let go past KEEP, newest kept
		for i = 1, ReviveService.KEEP + 5 do
			svc:processReceipt({ PlayerId = 11, ProductId = 1001, PurchaseId = "K" .. i })
		end
		local rec = serde.decode("json", store.values["r11"])
		eq(#rec.receipts, ReviveService.KEEP, "receipts kept")
		eq(rec.receipts[#rec.receipts], "K" .. (ReviveService.KEEP + 5), "the newest kept")
		eq(rec.credits, ReviveService.KEEP + 5, "every purchase a credit")
	end)
end

-- ---------- the game ----------

-- the unseeded generators fixed, as the oracles and the smoke run set them
local function unseeded()
	local Random = J.Random
	Random.JRandom.unseeded = function()
		return Random.JRandom.fromLong(0, 4242)
	end
	Random.resetGenerators()
	J.Collections.r = Random.JRandom.fromLong(0, 31 * 4242)
end

local app: any = nil

local function relaunch()
	local Game, Dungeon, GamesInProgress = J.Game, J.Dungeon, J.GamesInProgress
	if app ~= nil then
		app:destroy()
		app = nil
	end
	Game.instance = nil
	Game.sceneClass = nil
	Dungeon.hero = nil
	Dungeon.level = nil
	for i = 1, GamesInProgress.MAX_SLOTS do
		GamesInProgress.setUnknown(i)
	end
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
	J.Revive.reset()
	J.Revive.platform = nil
	-- what one game's death leaves in memory for the next: its ranking, its remains
	J.Rankings.INSTANCE.records = nil
	unseeded()
end

-- Bones keeps the remains a death left in its statics, and the next run of the same process finds
-- them on its floor: the runs here are compared floor for floor, so none is placed
local bonesGet = J.Bones.get
J.Bones.get = function(): any
	return nil
end

local function boot(svc: any): any
	local Game = J.Game
	local files = I.clientFiles(svc)
	Game.version = J.Rebrand.VERSION
	Game.versionCode = 932
	local platform = Class.make(J.PlatformSupport)
	platform.input = Input.new(I.root, I.uis)
	platform.density = function(): number
		return 1
	end
	platform.isDesktop = function(): boolean
		return false
	end
	Game.sceneClass = nil
	app = Class.make(J.ShatteredPixelDungeon, platform)
	I.setApp(app)
	Game.present = function(_list: any, _count: number) end
	app:create()
	app:resize(I.size[1], I.size[2])
	return files
end

-- frames until GameScene runs, the region's story tapped away
local function waitGame(limit: number)
	for _ = 1, limit do
		local name = C.sceneName()
		if name == "GameScene" and not J.Game.switchingScene() then
			I.settle()
			return
		end
		local s = J.Game.scene()
		if name == "InterlevelScene" then
			local b = s.btnContinue
			if b ~= nil and b.active and b:alpha() == 1 and not J.Game.switchingScene() then
				C.click(b)
				continue
			end
		end
		C.frame()
	end
	error("no GameScene, on " .. C.sceneName())
end

local function frames(n: number)
	for _ = 1, n do
		C.frame()
	end
end

-- a new Warrior on a custom seed, on floor 1, with the given store (nil: no revive sold)
local function newGame(seed: string, platform: any): any
	local Dungeon, SPDSettings, Badges, Game = J.Dungeon, J.SPDSettings, J.Badges, J.Game
	relaunch()
	local record = { class = "WARRIOR", seed = seed, log = function() end, findings = {}, notes = {} }
	I.begin(record)
	I.setDt(1 / 20)
	local store = I.fakeDataStore()
	local svc = I.server(store)
	local files = I.clientFiles(svc)
	-- an earlier session that won once (custom seeds need the VICTORY badge)
	SPDSettings.version(932)
	SPDSettings.intro(false)
	SPDSettings.victoryNagged(true)
	Dungeon.customSeedText = ""
	Badges.loadGlobal()
	Badges.unlock(Badges.Badge.VICTORY)
	Badges.saveGlobal(true)
	assert(files:push(), "pushed")
	svc:release(111)
	svc = I.server(store)
	files = boot(svc)
	for _ = 1, 600 do
		if C.sceneName() == "TitleScene" and not Game.switchingScene() then
			break
		end
		C.frame()
	end
	eq(C.sceneName(), "TitleScene", "the title")
	J.Revive.platform = platform
	local GamesInProgress = J.GamesInProgress
	GamesInProgress.curSlot = 1
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	GamesInProgress.randomizedClass = false
	SPDSettings.customSeed(seed)
	Dungeon.hero = nil
	Dungeon.daily = false
	Dungeon.dailyReplay = false
	Dungeon.initSeed()
	J.ActionIndicator.clearAction()
	J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND
	Game.switchScene(J.InterlevelScene)
	waitGame(1500)
	eq(#record.findings, 0, "no findings starting the game")
	return { store = store, svc = svc, files = files, record = record }
end

-- a store as RobuxRevive is to the game: prices per step (nil: not sold), purchases answered by
-- the test, credits taken from `credits`
local function fakePlatform(prices: { [number]: number }): any
	local p = { prices = prices, buys = {}, refreshed = {}, credits = 0, takes = 0 }
	function p:enabled(n: number): boolean
		return p.prices[math.min(n, 10)] ~= nil
	end
	function p:price(n: number): number?
		return p.prices[math.min(n, 10)]
	end
	function p:refresh(n: number)
		table.insert(p.refreshed, n)
	end
	function p:buy(n: number, done: (boolean) -> ())
		table.insert(p.buys, { n = n, done = done })
	end
	function p:take(done: (boolean) -> ())
		p.takes += 1
		local taken = p.credits > 0
		if taken then
			p.credits -= 1
		end
		J.Game.runOnRenderThread(function()
			done(taken)
		end)
	end
	-- answers the last purchase on the next frame
	function p.answer(bought: boolean)
		local b = p.buys[#p.buys]
		J.Game.runOnRenderThread(function()
			b.done(bought)
		end)
		C.frame()
	end
	return p
end

-- what the rankings are given
local function spyRankings(): { any }
	local submits = {}
	local Rankings = J.Rankings
	local INSTANCE = Rankings.INSTANCE
	INSTANCE.submit = function(self: any, win: boolean, cause: any): any
		local cls = if rawget(cause, "__fullName") ~= nil then cause else Class.of(cause)
		table.insert(submits, { win = win, cause = Class.simpleName(cls :: any) })
		return Rankings.submit(self, win, cause)
	end
	return submits
end

-- a rat beside the hero that always hits for 1000, and the hero resting until it falls
local function killHero(): any
	local Dungeon, Actor = J.Dungeon, J.Actor
	local hero = Dungeon.hero
	local rat = nil
	for _, m in Dungeon.level.mobs do
		if Class.isA(m, J.Rat) and m.killer then
			rat = m
		end
	end
	if rat == nil then
		local cell = -1
		for _, ofs in J.PathFinder.NEIGHBOURS8 do
			local c = hero.pos + ofs
			if Dungeon.level.passable[c] and Actor.findChar(c) == nil and not Dungeon.level.pit[c] then
				cell = c
				break
			end
		end
		check(cell ~= -1, "a free cell beside the hero")
		rat = Class.make(J.Rat)
		rat.killer = true
		rat.attackSkill = function(_self: any, _target: any): number
			return 10000
		end
		rat.damageRoll = function(_self: any): number
			return 1000
		end
		rat.pos = cell
		rat.state = rat.HUNTING
		J.GameScene.add(rat)
		frames(2)
	end
	for _ = 1, 60 do
		if not hero:isAlive() then
			break
		end
		if hero._ready then
			hero:rest(false)
		end
		C.frame()
	end
	check(not hero:isAlive(), "the rat killed the hero")
	return rat
end

local function styledButton(text: string): any
	return C.find(J.Game.scene(), function(g: any): boolean
		return Class.isA(g, J.StyledButton) and g.alive and g.parent ~= nil and g:text() == text
	end)
end

local NEW_GAME, MENU
local function labels()
	NEW_GAME = J.Messages.get(J.StartScene, "new")
	MENU = J.Messages.get(J.WndKeyBindings, "menu")
end

-- the remains a death leaves (the item they hold is drawn from the game's generator, which the
-- frames' effects also draw from, so it is not compared)
local function bones(): string
	if not J.FileUtils.fileExists("bones.dat") then
		return "none"
	end
	local b = J.FileUtils.bundleFromFile("bones.dat")
	return string.format(
		"level %d branch %d class %s",
		b:getInt("level"),
		b:getInt("branch"),
		b:getString("hero_class")
	)
end

-- what the death left: the run's files, the rankings, the bones, the dropped heaps
local function deathState(submits: { any }): string
	local Dungeon, GamesInProgress, FileUtils = J.Dungeon, J.GamesInProgress, J.FileUtils
	local out = {}
	table.insert(out, "game exists " .. tostring(GamesInProgress.gameExists(1)))
	local left = FileUtils.filesInDir(GamesInProgress.gameFolder(1))
	table.insert(out, "files left " .. #left)
	for _, s in submits do
		table.insert(out, `submit win={s.win} cause={s.cause}`)
	end
	local records = J.Rankings.INSTANCE.records
	if records ~= nil then
		for _, r in records do
			table.insert(
				out,
				string.format(
					"record %s win=%s depth=%d level=%d class=%s score=%d",
					Class.simpleName(r.cause),
					tostring(r.win),
					r.depth,
					r.herolevel,
					tostring(r.heroClass),
					r.score
				)
			)
		end
	end
	table.insert(out, "bones " .. bones())
	local cells, items = {}, 0
	for cell = 0, Dungeon.level:length() - 1 do
		local heap = Dungeon.level.heaps:get(cell)
		if heap ~= nil then
			table.insert(cells, cell)
			items += heap.items:size()
		end
	end
	table.insert(out, "heaps " .. table.concat(cells, ",") .. " items " .. items)
	table.insert(out, "backpack " .. Dungeon.hero.belongings.backpack.items:size() .. " hero at " .. Dungeon.hero.pos)
	table.insert(
		out,
		"hero alive "
			.. tostring(Dungeon.hero:isAlive())
			.. " in actors "
			.. tostring(J.Actor.all():contains(Dungeon.hero))
	)
	table.insert(out, "game won " .. tostring(J.Statistics.gameWon))
	return table.concat(out, "\n")
end

function spec.e_declined_the_death_is_the_originals()
	withIds(function()
		labels()
		-- the original: no revive sold
		newGame("REVIVE-ONE", nil)
		local submitsA = spyRankings()
		killHero()
		frames(4)
		check(styledButton(NEW_GAME) ~= nil, "the original's game over")
		eq(J.Revive.pending, nil, "nothing waits")
		local a = deathState(submitsA)
		eq(#submitsA, 1, "the original's death is ranked once")

		-- the same death with a revive on sale
		local store = fakePlatform({ [1] = 25 })
		newGame("REVIVE-ONE", store)
		local submitsB = spyRankings()
		local bonesBefore = bones()
		killHero()
		local p = J.Revive.pending
		check(p ~= nil, "the death waits")
		eq(#p.fails, 1, "the rat's Dungeon.fail held")
		eq(#submitsB, 0, "no ranking yet")
		check(J.GamesInProgress.gameExists(1), "the run is kept")
		check(bones() == bonesBefore, "no bones left yet: " .. bones())
		frames(4)
		local revive = styledButton("Revive - 25 R$")
		check(revive ~= nil and revive.visible, "the Revive button with the price Roblox gives")
		check(styledButton(NEW_GAME) ~= nil and styledButton(MENU) ~= nil, "the original's two buttons")
		-- the owner's order: Revive first, then New game, then Menu; a golden glow behind Revive
		local newGameBtn, menuBtn = styledButton(NEW_GAME), styledButton(MENU)
		check(revive.y < newGameBtn.y and newGameBtn.y < menuBtn.y, "Revive first, then New game and Menu")
		check(newGameBtn.y >= revive:bottom(), "New game below the Revive button, not over it")
		local glow = C.find(J.Game.scene(), function(g: any): boolean
			return Class.isA(g, J.Halo) and g.alive and g.parent ~= nil and g.visible
		end)
		check(glow ~= nil, "the glow is shown")
		check(
			math.abs((glow.x + glow:width() / 2) - (revive.x + revive:width() / 2)) < 1,
			"the glow is centred on the button"
		)
		eq(store.takes, 1, "an unused credit was looked for")
		-- the hero cannot be played while it waits
		check(not J.Dungeon.hero._ready, "no orders")
		-- the run saved while it waits (a pause, the autosave) stays a dead run
		J.Dungeon.saveAll()
		check(J.GamesInProgress.gameExists(1), "saved, still kept")

		C.click(styledButton(NEW_GAME))
		eq(J.Revive.pending, nil, "declined")
		check(styledButton("Revive - 25 R$") == nil, "the Revive button gone")
		local b = deathState(submitsB)
		eq(b, a, "the declined death left what the original's leaves")
		frames(3)
		eq(C.sceneName(), "HeroSelectScene", "New game went on to the hero selection")
	end)
end

function spec.f_bought_the_hero_rises_at_full_health_with_everything()
	withIds(function()
		labels()
		local store = fakePlatform({ [1] = 25, [2] = 50 })
		newGame("REVIVE-TWO", store)
		local submits = spyRankings()
		local Dungeon = J.Dungeon
		local hero = Dungeon.hero
		local items = hero.belongings.backpack.items:size()
		local weapon, armor = hero.belongings:weapon(), hero.belongings:armor()
		killHero()
		frames(4)
		C.click(styledButton("Revive - 25 R$"))
		eq(#store.buys, 1, "the purchase opened")
		eq(store.buys[1].n, 1, "for the first revive")
		check(J.Revive.prompting, "the prompt is open")
		-- while it is open, the death cannot end
		C.click(styledButton(NEW_GAME))
		frames(3)
		check(J.Revive.pending ~= nil and C.sceneName() == "GameScene", "still waiting")
		eq(#submits, 0, "still no ranking")

		store.answer(true)
		check(hero:isAlive(), "the hero rises")
		eq(hero.HP, hero.HT, "at full health")
		eq(J.Revive.pending, nil, "nothing waits")
		eq(J.Revive.count, 1, "one revive in the run")
		check(hero:buff(J.Invulnerability) ~= nil, "invulnerable for a moment, as with an ankh")
		eq(hero.belongings.backpack.items:size(), items, "every item kept")
		check(hero.belongings:weapon() == weapon and hero.belongings:armor() == armor, "equipment kept")
		eq(#submits, 0, "no ranking")
		check(J.GamesInProgress.gameExists(1), "the run goes on")
		check(styledButton(NEW_GAME) == nil and styledButton(MENU) == nil, "the game over screen gone")
		eq(J.Statistics.ankhsUsed, 0, "no ankh was used")
		-- saved at once with the run's revive count
		local saved = J.FileUtils.bundleFromFile(J.GamesInProgress.gameFile(1))
		eq(saved:getInt("roguelike_revives"), 1, "the count in the run's save")
		check(not saved:contains("roguelike_death"), "no waiting death in the save")

		-- the game goes on
		local t = J.Actor.now()
		I.settle()
		check(hero._ready and J.Actor.processing(), "the hero takes orders again")
		hero:rest(false)
		I.settle()
		check(J.Actor.now() > t, "time goes on")

		-- the next death offers the second step's price
		killHero()
		frames(4)
		check(styledButton("Revive - 50 R$") ~= nil, "the second revive costs the second step")
		store.answer(false)
		check(J.Revive.pending ~= nil and not J.Revive.prompting, "not bought: the death still waits")
		C.click(styledButton(MENU))
		eq(J.Revive.pending, nil, "declined from Menu")
		eq(#submits, 1, "ranked once")
		check(not J.GamesInProgress.gameExists(1), "the run is over")
		check(C.find(J.Game.scene(), function(g: any): boolean
			return Class.isA(g, J.WndGame)
		end) ~= nil, "the menu opened")
	end)
end

function spec.g_a_death_left_waiting_comes_back_after_a_reload()
	withIds(function()
		labels()
		local store = fakePlatform({ [1] = 25 })
		local ctx = newGame("REVIVE-THREE", store)
		killHero()
		frames(4)
		-- the player leaves: the run is saved as it is, and read by a new server and client
		J.Dungeon.saveAll()
		assert(ctx.files:push(), "pushed")
		ctx.svc:release(111)
		ctx.svc = I.server(ctx.store)
		ctx.files = I.clientFiles(ctx.svc)
		J.Revive.reset()
		J.GamesInProgress.setUnknown(1)
		check(J.GamesInProgress.check(1) ~= nil, "the run is listed")
		local submits = spyRankings()
		J.GamesInProgress.curSlot = 1
		J.Dungeon.hero = nil
		J.ActionIndicator.clearAction()
		J.InterlevelScene.mode = J.InterlevelScene.Mode.CONTINUE
		J.Game.switchScene(J.InterlevelScene)
		waitGame(1500)
		frames(4)
		local p = J.Revive.pending
		check(p ~= nil, "the death waits again")
		check(p.cause == J.Rat, "its cause read back: " .. tostring(p.cause))
		check(#p.fails == 1 and p.fails[1] == J.Rat, "the held ranking read back")
		check(not J.Dungeon.hero:isAlive(), "the hero is still dead")
		check(styledButton("Revive - 25 R$") ~= nil, "offered again")
		C.click(styledButton(NEW_GAME))
		eq(#submits, 1, "declined: ranked once")
		eq(submits[1].cause, "Rat", "killed by the rat")
		check(not J.GamesInProgress.gameExists(1), "the run is over")

		-- a waiting death whose revive is no longer sold ends when the run is loaded
		local store2 = fakePlatform({ [1] = 25 })
		ctx = newGame("REVIVE-FOUR", store2)
		killHero()
		frames(4)
		J.Dungeon.saveAll()
		J.Revive.reset()
		store2.prices = {}
		submits = spyRankings()
		J.GamesInProgress.setUnknown(1)
		J.Dungeon.hero = nil
		J.InterlevelScene.mode = J.InterlevelScene.Mode.CONTINUE
		J.Game.switchScene(J.InterlevelScene)
		waitGame(1500)
		frames(4)
		eq(J.Revive.pending, nil, "nothing waits")
		eq(#submits, 1, "ranked as the original ranks it")
		check(not J.GamesInProgress.gameExists(1), "the run is over")
		check(styledButton(NEW_GAME) ~= nil, "the original's game over")
		check(C.find(J.Game.scene(), function(g: any): boolean
			return Class.isA(g, J.StyledButton) and g.alive and string.find(g:text(), "R%$") ~= nil
		end) == nil, "no Revive button")
	end)
end

-- A cause of death that writes its own ranking and badge (a Hero.Doom: hunger) does so only when
-- the death ends, also after a reload, where the cause is made again from its class.
function spec.h_a_doom_ranks_and_badges_when_the_death_ends()
	withIds(function()
		labels()
		local store = fakePlatform({ [1] = 25 })
		local ctx = newGame("REVIVE-FIVE", store)
		local submits = spyRankings()
		local badges = 0
		local validate = J.Badges.validateDeathFromHunger
		J.Badges.validateDeathFromHunger = function()
			badges += 1
			validate()
		end
		local hero = J.Dungeon.hero
		local hunger = hero:buff(J.Hunger)
		check(hunger ~= nil, "the hero is hungry")
		hero:damage(hero.HP + 10, hunger)
		check(J.Revive.pending ~= nil, "the death waits")
		eq(#submits, 0, "not ranked")
		eq(badges, 0, "no badge yet")
		frames(4)
		J.Dungeon.saveAll()
		assert(ctx.files:push(), "pushed")
		J.Revive.reset()
		J.GamesInProgress.setUnknown(1)
		J.Dungeon.hero = nil
		J.InterlevelScene.mode = J.InterlevelScene.Mode.CONTINUE
		J.Game.switchScene(J.InterlevelScene)
		waitGame(1500)
		frames(4)
		local p = J.Revive.pending
		check(p ~= nil and Class.isA(p.cause, J.Hunger), "the cause made again as a Hunger")
		C.click(styledButton(NEW_GAME))
		eq(#submits, 1, "ranked once")
		eq(submits[1].cause, "Hunger", "starved")
		J.Badges.validateDeathFromHunger = validate
		eq(badges, 1, "the hunger badge, as the original gives it")
	end)
end

function spec.__cleanup()
	J.Bones.get = bonesGet
	relaunch()
	I.setApp(nil)
end

return spec
