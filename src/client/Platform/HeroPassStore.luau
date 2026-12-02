-- The client's side of the heroes sold as game passes (docs/DECISIONS.md D10): the store
-- src/shared/HeroPasses.luau calls as HeroPasses.platform. It reads which passes the player owns and
-- their prices, and opens the purchase.
--
-- Prices are never written in the game: Roblox's managed pricing may change them at any time and
-- per player. Each pass's price is read with
-- MarketplaceService:GetProductInfo(id, Enum.InfoType.GamePass).PriceInRobux when the game starts;
-- a read that fails keeps the last price read, and a pass never read has no price, so it is not
-- offered. Ownership is read with UserOwnsGamePassAsync when the game starts; a read that fails is
-- tried again a few times, and until it succeeds the pass counts as not owned (the original's
-- unlocks still work).
--
-- A purchase: PromptGamePassPurchase, then PromptGamePassPurchaseFinished for this player and pass.
-- Bought, the pass is owned at once (Roblox may answer UserOwnsGamePassAsync from a cache for a
-- while). Callbacks run on the game's frame.
--
-- Everything Roblox is given to new(), so the module runs in Lune (tests/spec/hero_passes.spec):
--   market      MarketplaceService (GetProductInfo, UserOwnsGamePassAsync, PromptGamePassPurchase,
--               PromptGamePassPurchaseFinished)
--   player      the local Player (UserId)
--   infoType    Enum.InfoType.GamePass
--   defer       runs a function on the game's next frame (Game.runOnRenderThread)
--   spawn, wait task.spawn, task.wait
--   passes      src/shared/HeroPasses
--   log         warn

local HeroPassStore = {}
HeroPassStore.__index = HeroPassStore

-- tries of an ownership read that fails, a few seconds apart
HeroPassStore.OWN_TRIES = 5
-- seconds a purchase prompt may stay open before done(false)
HeroPassStore.PROMPT_LIMIT = 600

function HeroPassStore.new(opts: any): any
	local self = setmetatable({}, HeroPassStore)
	self.market = opts.market
	self.player = opts.player
	self.infoType = opts.infoType
	self.defer = opts.defer
	self.spawn = opts.spawn
	self.wait = opts.wait
	self.passes = opts.passes
	self.log = opts.log or print
	-- pass id -> its price in Robux, as last read
	self.prices = {} :: { [number]: number }
	-- pass id -> owned
	self.owned = {} :: { [number]: boolean }
	return self
end

function HeroPassStore:owns(id: number): boolean
	return self.owned[id] == true
end

function HeroPassStore:price(id: number): number?
	return self.prices[id]
end

-- reads a pass's price (yields)
function HeroPassStore:readPrice(id: number)
	local ok, info = pcall(function()
		return self.market:GetProductInfo(id, self.infoType)
	end)
	if not ok or type(info) ~= "table" then
		self.log("[heroes] the price of pass " .. id .. " could not be read: " .. tostring(info))
		return
	end
	local price = info.PriceInRobux
	if info.IsForSale == false or type(price) ~= "number" or price <= 0 then
		self.prices[id] = nil
	else
		self.prices[id] = price
	end
end

-- reads whether the player owns a pass (yields), tried again while it fails
function HeroPassStore:readOwned(id: number)
	for try = 1, HeroPassStore.OWN_TRIES do
		local ok, owns = pcall(function()
			return self.market:UserOwnsGamePassAsync(self.player.UserId, id)
		end)
		if ok then
			if owns == true then
				self.owned[id] = true
			end
			return
		end
		if try < HeroPassStore.OWN_TRIES then
			self.wait(2 * try)
		else
			self.log("[heroes] whether pass " .. id .. " is owned could not be read: " .. tostring(owns))
		end
	end
end

-- reads every made pass's price and ownership, in the background (the client's start)
function HeroPassStore:prefetch()
	local keys = table.clone(self.passes.HEROES)
	table.insert(keys, "ALL")
	for _, key in keys do
		local id = self.passes.id(key)
		if id ~= 0 then
			self.spawn(self.readOwned, self, id)
			self.spawn(self.readPrice, self, id)
		end
	end
end

-- the purchase of a pass; done(true) on the game's frame once it is owned, done(false) when it was
-- not bought or failed
function HeroPassStore:buy(id: number, done: (boolean) -> ())
	local finished = false
	local connection: any = nil
	local function finish(result: boolean)
		if finished then
			return
		end
		finished = true
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		self.defer(function()
			done(result)
		end)
	end
	if id == 0 then
		finish(false)
		return
	end
	if self.owned[id] then
		finish(true)
		return
	end
	connection = self.market.PromptGamePassPurchaseFinished:Connect(
		function(who: any, passId: number, isPurchased: boolean)
			if who ~= self.player or passId ~= id then
				return
			end
			if isPurchased then
				self.owned[id] = true
			end
			finish(isPurchased == true)
		end
	)
	local ok, err = pcall(function()
		self.market:PromptGamePassPurchase(self.player, id)
	end)
	if not ok then
		self.log("[heroes] the purchase could not open: " .. tostring(err))
		finish(false)
		return
	end
	self.spawn(function()
		self.wait(HeroPassStore.PROMPT_LIMIT)
		finish(false)
	end)
end

return HeroPassStore
