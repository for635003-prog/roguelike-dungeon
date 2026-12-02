-- The client's side of the revive for Robux (docs/DECISIONS.md D9): the store src/shared/Revive.luau
-- calls as Revive.platform. It reads the prices, opens the purchase and takes the credit the server
-- grants for it (src/server/ReviveService.luau).
--
-- Prices are never written in the game: Roblox's managed pricing (price optimization, regional
-- pricing) may change them at any time and per player. Each product's price is read with
-- MarketplaceService:GetProductInfo(id, Enum.InfoType.Product).PriceInRobux: every step's product
-- when the game starts, and the next revive's again at each death and each game over screen with a
-- revive. A price is kept for the session; a read that fails keeps the last price read, and a
-- product never read (or not made: id 0, or not for sale) has no price, so no revive is offered
-- and the death is the original's.
--
-- A purchase: PromptProductPurchase, then PromptProductPurchaseFinished for this player and
-- product. Bought, the credit is taken from the server (op "take") once ProcessReceipt has stored
-- it, asked every second for up to TAKE_TRIES seconds. The callbacks run on the game's frame.
--
-- Everything Roblox is given to new(), so the module runs in Lune (tests/spec/robux_revive.spec):
--   market      MarketplaceService (GetProductInfo, PromptProductPurchase,
--               PromptProductPurchaseFinished)
--   player      the local Player (UserId)
--   infoType    Enum.InfoType.Product
--   invoke      asks the server's Revive remote and yields for its answer
--   defer       runs a function on the game's next frame (Game.runOnRenderThread)
--   spawn, wait task.spawn, task.wait
--   products    src/shared/Products
--   log         warn

local RobuxRevive = {}
RobuxRevive.__index = RobuxRevive

-- seconds the credit of a purchase is waited for
RobuxRevive.TAKE_TRIES = 60
-- seconds a purchase prompt may stay open before the death may end again (its credit, if it is
-- bought later, is used at the next game over screen)
RobuxRevive.PROMPT_LIMIT = 600

function RobuxRevive.new(opts: any): any
	local self = setmetatable({}, RobuxRevive)
	self.market = opts.market
	self.player = opts.player
	self.infoType = opts.infoType
	self.invoke = opts.invoke
	self.defer = opts.defer
	self.spawn = opts.spawn
	self.wait = opts.wait
	self.products = opts.products
	self.log = opts.log or print
	-- product id -> its price in Robux, as last read
	self.prices = {} :: { [number]: number }
	-- product id -> a read is running
	self.reading = {} :: { [number]: boolean }
	return self
end

-- whether the n-th revive of a run has a product
function RobuxRevive:enabled(n: number): boolean
	return self.products.reviveProduct(n) ~= 0
end

-- the n-th revive's price, or nil when it is not known
function RobuxRevive:price(n: number): number?
	local id = self.products.reviveProduct(n)
	if id == 0 then
		return nil
	end
	return self.prices[id]
end

-- reads a product's price (yields)
function RobuxRevive:read(id: number)
	if id == 0 or self.reading[id] then
		return
	end
	self.reading[id] = true
	local ok, info = pcall(function()
		return self.market:GetProductInfo(id, self.infoType)
	end)
	self.reading[id] = nil
	if not ok or type(info) ~= "table" then
		self.log("[revive] the price of product " .. id .. " could not be read: " .. tostring(info))
		return
	end
	local price = info.PriceInRobux
	if info.IsForSale == false or type(price) ~= "number" or price <= 0 then
		self.prices[id] = nil
	else
		self.prices[id] = price
	end
end

-- reads the n-th revive's price again, in the background
function RobuxRevive:refresh(n: number)
	local id = self.products.reviveProduct(n)
	if id ~= 0 then
		self.spawn(self.read, self, id)
	end
end

-- reads every step's price, in the background (the client's start)
function RobuxRevive:prefetch()
	for n = 1, self.products.STEPS do
		self:refresh(n)
	end
end

-- asks the server for a credit (yields); true when one was taken
function RobuxRevive:takeNow(): boolean
	local ok, answer = pcall(self.invoke, { op = "take" })
	if not ok then
		self.log("[revive] taking a credit failed: " .. tostring(answer))
		return false
	end
	return type(answer) == "table" and answer.ok == true and answer.taken == true
end

-- takes a credit bought earlier, if there is one; done(taken) on the game's frame
function RobuxRevive:take(done: (boolean) -> ())
	self.spawn(function()
		local taken = self:takeNow()
		self.defer(function()
			done(taken)
		end)
	end)
end

-- the purchase of the n-th revive; done(true) on the game's frame once its credit was taken,
-- done(false) when it was not bought, failed or its credit never came
function RobuxRevive:buy(n: number, done: (boolean) -> ())
	local id = self.products.reviveProduct(n)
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
	local userId = self.player.UserId
	connection = self.market.PromptProductPurchaseFinished:Connect(
		function(who: number, productId: number, isPurchased: boolean)
			if who ~= userId or productId ~= id or finished then
				return
			end
			if connection ~= nil then
				connection:Disconnect()
				connection = nil
			end
			if not isPurchased then
				finish(false)
				return
			end
			-- ProcessReceipt stores the credit on the server; it may come a little after this
			self.spawn(function()
				for _ = 1, RobuxRevive.TAKE_TRIES do
					if finished then
						return
					end
					if self:takeNow() then
						finish(true)
						return
					end
					self.wait(1)
				end
				self.log("[revive] the credit of a purchase did not come: it is used at the next game over")
				finish(false)
			end)
		end
	)
	local ok, err = pcall(function()
		self.market:PromptProductPurchase(self.player, id)
	end)
	if not ok then
		self.log("[revive] the purchase could not open: " .. tostring(err))
		finish(false)
		return
	end
	-- a prompt that never reports back does not hold the death for ever
	self.spawn(function()
		self.wait(RobuxRevive.PROMPT_LIMIT)
		if connection ~= nil then
			finish(false)
		end
	end)
end

return RobuxRevive
