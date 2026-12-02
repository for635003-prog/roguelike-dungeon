-- The heroes sold as game passes (docs/DECISIONS.md D10; src/shared/HeroPasses.luau,
-- src/client/Platform/HeroPassStore.luau).
--
-- - Unlocks: a hero is unlocked by its badge (the original), its own pass or the all-heroes pass;
--   nothing is owned without a store, and a pass with id 0 is not made.
-- - Offers: a locked hero offers its pass, then the bundle, each only when made, not owned and
--   priced; the price is the one Roblox reports, never one written in the game.
-- - The store: prices and ownership read at start (a failing ownership read tried again), a
--   purchase owned at once when Roblox says it was bought.
-- - The hero select screen, headless as tests/lib/smoke_client drives the client: a locked hero
--   with nothing to offer shows the original's message; with offers, the same text with one button
--   per offer; bought, the hero is selected.
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local C = require("../lib/smoke_client")
local I = C.internal
local Input = L.client("Platform/Input")
local HeroPassStore = L.client("Platform/HeroPassStore")
local HeroPasses = L.shared("HeroPasses")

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

-- pass ids 2001.. for the heroes and 2009 for the bundle while fn runs (none: every id 0)
local function withIds(fn: () -> (), none: boolean?)
	local saved = table.clone(HeroPasses.PASS)
	for i, key in HeroPasses.HEROES do
		HeroPasses.PASS[key] = if none then 0 else 2000 + i
	end
	HeroPasses.PASS.ALL = if none then 0 else 2009
	local ok, err = pcall(fn)
	for key, id in saved do
		HeroPasses.PASS[key] = id
	end
	HeroPasses.platform = nil
	if not ok then
		error(err, 0)
	end
end

-- a store as HeroPassStore is to the game: owned ids, prices per id, purchases answered by the test
local function fakePlatform(owned: { [number]: boolean }, prices: { [number]: number }): any
	local p = { owned = owned, prices = prices, buys = {} }
	function p:owns(id: number): boolean
		return p.owned[id] == true
	end
	function p:price(id: number): number?
		return p.prices[id]
	end
	function p:buy(id: number, done: (boolean) -> ())
		table.insert(p.buys, { id = id, done = done })
	end
	return p
end

-- ---------- unlocks and offers ----------

function spec.a_made_passes_start_at_their_prices()
	for _, key in HeroPasses.HEROES do
		check(HeroPasses.PASS[key] > 0, key .. "'s pass is made")
		eq(HeroPasses.startPrice(key), 49, key .. " starts at 49 R$")
		check(J.HeroClass[key] ~= nil, key .. " is a hero class")
	end
	check(HeroPasses.PASS.ALL > 0, "the bundle's pass is made")
	eq(HeroPasses.startPrice("ALL"), 149, "the bundle starts at 149 R$")
end

function spec.b_a_pass_unlocks_its_hero_and_the_bundle_every_hero()
	J.Badges.loadGlobal()
	withIds(function()
		check(not HeroPasses.unlocks("MAGE"), "no store, nothing owned")
		HeroPasses.platform = fakePlatform({ [2001] = true }, {})
		check(HeroPasses.unlocks("MAGE"), "the mage's pass")
		check(not HeroPasses.unlocks("ROGUE"), "not the rogue")
		check(not HeroPasses.unlocks("WARRIOR"), "the warrior is never sold")
		check(not HeroPasses.unlocks("ALL"), "ALL is not a hero")
		check(J.HeroClass.MAGE:isUnlocked(), "HeroClass sees the pass")
		check(not J.HeroClass.ROGUE:isUnlocked(), "nor the rogue there")
		HeroPasses.platform = fakePlatform({ [2009] = true }, {})
		for _, key in HeroPasses.HEROES do
			check(HeroPasses.unlocks(key), key .. " by the bundle")
			check(J.HeroClass[key]:isUnlocked(), key .. " unlocked in HeroClass")
		end
	end)
	withIds(function()
		-- a pass not made is never owned, even if the store says so of id 0
		HeroPasses.platform = fakePlatform({ [0] = true }, { [0] = 49 })
		check(not HeroPasses.unlocks("MAGE"), "no pass, no unlock")
		eq(#HeroPasses.offers("MAGE"), 0, "no pass, no offer")
	end, true)
end

function spec.c_a_locked_hero_offers_its_pass_then_the_bundle()
	withIds(function()
		eq(#HeroPasses.offers("MAGE"), 0, "no store, no offer")
		local p = fakePlatform({}, { [2001] = 55, [2009] = 160 })
		HeroPasses.platform = p
		local o = HeroPasses.offers("MAGE")
		eq(#o, 2, "two offers")
		eq(o[1].key, "MAGE", "its own first")
		eq(o[1].price, 55, "at Roblox's price")
		eq(o[2].key, "ALL", "then the bundle")
		eq(o[2].price, 160, "at its price")
		-- the rogue's price is not known: only the bundle
		o = HeroPasses.offers("ROGUE")
		eq(#o, 1, "one offer")
		eq(o[1].key, "ALL", "the bundle")
		-- the bundle owned: nothing more to sell (every hero unlocked by it)
		p.owned[2009] = true
		eq(#HeroPasses.offers("MAGE"), 0, "nothing once the bundle is owned")
		p.owned[2009] = nil
		p.prices[2009] = 0
		eq(#HeroPasses.offers("ROGUE"), 0, "a price of 0 is no price")
		eq(#HeroPasses.offers("WARRIOR"), 0, "the warrior is never sold")
		-- buying goes to the store with the pass id
		local result = nil
		HeroPasses.buy("ALL", function(b: boolean)
			result = b
		end)
		eq(p.buys[1].id, 2009, "the bundle's pass")
		p.buys[1].done(true)
		eq(result, true, "bought")
	end)
	withIds(function()
		local result = nil
		HeroPasses.platform = fakePlatform({}, {})
		HeroPasses.buy("MAGE", function(b: boolean)
			result = b
		end)
		eq(result, false, "a pass not made is not bought")
	end, true)
end

-- ---------- the store ----------

-- a MarketplaceService: price 10 * id - 20000 (2001 -> 10, ...), owned ids in `owns`
local function fakeMarket(): any
	local m = { infos = {}, owns = {}, failOwn = 0, ownCalls = 0, prompts = {}, handlers = {} }
	function m:GetProductInfo(id: number, infoType: any): any
		assert(infoType == "GamePass", "asked as a game pass")
		return m.infos[id] or { PriceInRobux = 10 * id - 20000, IsForSale = true }
	end
	function m:UserOwnsGamePassAsync(userId: number, id: number): boolean
		assert(userId == 7, "the player's id")
		m.ownCalls += 1
		if m.failOwn > 0 then
			m.failOwn -= 1
			error("HTTP 500", 0)
		end
		return m.owns[id] == true
	end
	m.PromptGamePassPurchaseFinished = {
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
	function m:PromptGamePassPurchase(_player: any, id: number)
		table.insert(m.prompts, id)
	end
	function m.finish(player: any, id: number, bought: boolean)
		for _, fn in table.clone(m.handlers) do
			fn(player, id, bought)
		end
	end
	return m
end

local function newStore(market: any): any
	local deferred = {}
	local player = { UserId = 7 }
	local s = HeroPassStore.new({
		market = market,
		player = player,
		infoType = "GamePass",
		defer = function(fn: () -> ())
			table.insert(deferred, fn)
		end,
		spawn = function(fn: any, ...: any)
			local co = coroutine.create(fn)
			local ok, err = coroutine.resume(co, ...)
			assert(ok, err)
		end,
		-- the prompt's guard never fires here; every other wait is over at once
		wait = function(sec: number)
			if sec >= HeroPassStore.PROMPT_LIMIT then
				coroutine.yield()
			end
		end,
		passes = HeroPasses,
		log = function() end,
	})
	s.deferred = deferred
	s.playerObj = player
	return s
end

local function runDeferred(s: any)
	local list = table.clone(s.deferred)
	table.clear(s.deferred)
	for _, fn in list do
		fn()
	end
end

function spec.d_the_store_reads_prices_and_ownership_and_sells()
	withIds(function()
		local m = fakeMarket()
		m.owns[2003] = true
		m.infos[2004] = { PriceInRobux = 49, IsForSale = false }
		m.failOwn = 2
		local s = newStore(m)
		s:prefetch()
		eq(s:price(2001), 10, "the mage's price as Roblox reports it")
		eq(s:price(2009), 90, "the bundle's")
		eq(s:price(2004), nil, "not for sale: no price")
		check(s:owns(2003), "owned, read after two failed tries")
		check(not s:owns(2001), "not owned")
		HeroPasses.platform = s
		check(J.HeroClass.HUNTRESS:isUnlocked(), "the huntress through the store")

		-- a purchase: owned when Roblox says it was bought
		local result = nil
		s:buy(2001, function(b: boolean)
			result = b
		end)
		eq(m.prompts[1], 2001, "the prompt opened for the pass")
		m.finish({ UserId = 99 }, 2001, true)
		m.finish(s.playerObj, 2002, true)
		runDeferred(s)
		eq(result, nil, "another player's or pass's purchase is not ours")
		m.finish(s.playerObj, 2001, true)
		runDeferred(s)
		eq(result, true, "bought")
		check(s:owns(2001), "owned at once")
		eq(#m.handlers, 0, "the listener let go")

		-- declined
		s:buy(2002, function(b: boolean)
			result = b
		end)
		m.finish(s.playerObj, 2002, false)
		runDeferred(s)
		eq(result, false, "declined")
		check(not s:owns(2002), "not owned")

		-- an owned pass is not sold again
		local before = #m.prompts
		s:buy(2003, function(b: boolean)
			result = b
		end)
		runDeferred(s)
		eq(result, true, "already owned")
		eq(#m.prompts, before, "no prompt")
	end)
end

-- ---------- the hero select screen ----------

local app: any = nil

local function boot()
	local Game = J.Game
	if app ~= nil then
		app:destroy()
		app = nil
	end
	Game.instance = nil
	Game.sceneClass = nil
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
	local svc = I.server(I.fakeDataStore())
	I.clientFiles(svc)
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
	app = Class.make(J.ShatteredPixelDungeon, platform)
	I.setApp(app)
	Game.present = function(_list: any, _count: number) end
	app:create()
	app:resize(I.size[1], I.size[2])
	local SPDSettings = J.SPDSettings
	SPDSettings.version(932)
	SPDSettings.intro(false)
	SPDSettings.victoryNagged(true)
	for _ = 1, 600 do
		if C.sceneName() == "TitleScene" and not Game.switchingScene() then
			break
		end
		C.frame()
	end
	eq(C.sceneName(), "TitleScene", "the title")
	J.GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	Game.switchScene(J.HeroSelectScene)
	for _ = 1, 120 do
		if C.sceneName() == "HeroSelectScene" and not Game.switchingScene() then
			break
		end
		C.frame()
	end
	eq(C.sceneName(), "HeroSelectScene", "the hero select screen")
	C.frame()
	return J.Game.scene()
end

local function heroBtn(scene: any, cl: any): any
	for i = 0, scene.heroBtns:size() - 1 do
		local b = scene.heroBtns:get(i)
		if b.cl == cl then
			return b
		end
	end
	error("no button for " .. cl:name())
end

local function topWindow(): any
	local ws = I.windows()
	return ws[#ws]
end

function spec.e_the_hero_select_screen_sells_a_locked_hero()
	withIds(function()
		local scene = boot()
		local mage = J.HeroClass.MAGE
		check(not mage:isUnlocked(), "the mage is locked on a new account")

		-- nothing to offer: the original's message
		HeroPasses.platform = fakePlatform({}, {})
		heroBtn(scene, mage):onClick()
		C.frame()
		local w = topWindow()
		check(w ~= nil and Class.isA(w, J.WndMessage), "the original's message")
		w:hide()
		C.frame()

		-- offers: the same text with a button for each
		local p = fakePlatform({}, { [2001] = 55, [2009] = 160 })
		HeroPasses.platform = p
		heroBtn(scene, mage):onClick()
		C.frame()
		w = topWindow()
		check(w ~= nil and Class.isA(w, J.WndOptions), "the offer window")
		local labels = {}
		for _, b in
			I.findAll(w, function(x: any): boolean
				return Class.isA(x, J.RedButton)
			end, {})
		do
			table.insert(labels, b:text())
		end
		eq(#labels, 2, "two buttons")
		eq(labels[1], "Unlock - 55 R$", "its own pass")
		eq(labels[2], "All heroes - 160 R$", "the bundle")
		eq(J.GamesInProgress.selectedClass, J.HeroClass.WARRIOR, "nothing selected yet")

		-- declined: nothing changes
		w:hide()
		w:onSelect(0)
		eq(p.buys[1].id, 2001, "the mage's pass")
		p.buys[1].done(false)
		eq(J.GamesInProgress.selectedClass, J.HeroClass.WARRIOR, "declined, still the warrior")

		-- bought: unlocked and selected
		heroBtn(scene, mage):onClick()
		C.frame()
		w = topWindow()
		w:hide()
		w:onSelect(1)
		eq(p.buys[2].id, 2009, "the bundle's pass")
		p.owned[2009] = true
		p.buys[2].done(true)
		check(mage:isUnlocked(), "unlocked")
		eq(J.GamesInProgress.selectedClass, mage, "the mage selected")
		check(J.HeroClass.CLERIC:isUnlocked(), "the bundle unlocks the cleric too")
	end)
end

function spec.__cleanup()
	if app ~= nil then
		app:destroy()
		app = nil
	end
	J.Game.instance = nil
	J.Game.sceneClass = nil
	HeroPasses.platform = nil
	I.setApp(nil)
end

return spec
