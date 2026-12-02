-- The server's side of the revive for Robux (docs/DECISIONS.md D9; src/shared/Revive.luau).
--
-- A purchase of any revive product (src/shared/Products) is one credit for the buyer.
-- MarketplaceService.ProcessReceipt (init.server.luau) calls processReceipt, which adds the credit
-- and records the receipt's PurchaseId in the same DataStore write, so a receipt Roblox sends
-- again (after a NotProcessedYet, a crash, the player coming back) never adds a second credit: it
-- answers "granted" only once that write has succeeded. The client takes the credit (op "take")
-- and revives the hero; a credit it could not take (the game closed first) waits for the next
-- death screen.
--
-- One key per player, "r<userId>": { v = 1, credits = <credits not used>, receipts = { PurchaseId,
-- ... } }, the last KEEP purchase ids, newest last. Every change is an UpdateAsync, so two servers
-- (a receipt on one, the player on another) cannot lose each other's change.
--
-- Runs in Lune with a fake DataStore (tests/spec/robux_revive.spec.luau): the store, wait and log
-- are given to new(). A store is any object with UpdateAsync(key, transform) as Roblox's (the
-- transform gets the old value and returns the new one and the user ids, or nil to change
-- nothing); without one the credits stay in memory (Studio without API access).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local Products =
	require(if typeof(Shared) == "Instance" then Shared:WaitForChild("Products") else Shared.Products) :: any

local ReviveService = {}
ReviveService.__index = ReviveService

ReviveService.RETRIES = 5
-- purchase ids remembered per player: Roblox sends a receipt again only until it is granted
ReviveService.KEEP = 100

-- ---------- a DataStore in memory ----------

local MemoryStore = {}
MemoryStore.__index = MemoryStore
ReviveService.MemoryStore = MemoryStore

function MemoryStore.new(): any
	return setmetatable({ values = {} }, MemoryStore)
end

function MemoryStore:UpdateAsync(key: string, transform: (any) -> any): any
	local new = transform(self.values[key])
	if new ~= nil then
		self.values[key] = new
	end
	return new
end

-- ---------- the service ----------

-- new({ store?, wait?, log?, retries?, products? })
function ReviveService.new(opts: any): any
	local self = setmetatable({}, ReviveService)
	self.store = opts.store or MemoryStore.new()
	self.wait = opts.wait or function(_s: number) end
	self.log = opts.log or print
	self.retries = opts.retries or ReviveService.RETRIES
	self.products = opts.products or Products
	-- credits not used, per player, as this server last wrote or read them (nil: not known yet)
	self.known = {} :: { [number]: number }
	if opts.store == nil then
		self.log("[revive] no DataStore: credits are kept in memory and lost when the server closes")
	end
	return self
end

local function key(userId: number): string
	return "r" .. userId
end

local function record(old: any): any
	if type(old) == "table" and old.v == 1 and type(old.credits) == "number" and type(old.receipts) == "table" then
		return { v = 1, credits = old.credits, receipts = table.clone(old.receipts) }
	end
	return { v = 1, credits = 0, receipts = {} }
end

-- UpdateAsync with retries and a doubling wait; returns whether it went through
function ReviveService:update(userId: number, transform: (any) -> any): boolean
	local delay = 1
	for attempt = 1, self.retries do
		local ok, err = pcall(function()
			self.store:UpdateAsync(key(userId), transform)
		end)
		if ok then
			return true
		end
		self.log(
			string.format("[revive] %s failed (try %d of %d): %s", key(userId), attempt, self.retries, tostring(err))
		)
		if attempt < self.retries then
			self.wait(delay)
			delay *= 2
		end
	end
	return false
end

-- ProcessReceipt: true (PurchaseGranted) once the credit is stored, or was for this receipt
-- before; false (NotProcessedYet) when it could not be stored, or the product is not a revive.
function ReviveService:processReceipt(info: any): boolean
	if type(info) ~= "table" or not self.products.isRevive(info.ProductId) then
		return false
	end
	local userId, purchaseId = info.PlayerId, info.PurchaseId
	if type(userId) ~= "number" or type(purchaseId) ~= "string" or purchaseId == "" then
		return false
	end
	local credits = nil
	local ok = self:update(userId, function(old: any): any
		local rec = record(old)
		credits = rec.credits
		if table.find(rec.receipts, purchaseId) then
			-- granted before: nothing to write
			return nil
		end
		rec.credits += 1
		credits = rec.credits
		table.insert(rec.receipts, purchaseId)
		while #rec.receipts > ReviveService.KEEP do
			table.remove(rec.receipts, 1)
		end
		return rec, { userId }
	end)
	if not ok then
		return false
	end
	self.known[userId] = credits
	return true
end

-- Takes one credit of the player's. True when there was one.
function ReviveService:take(userId: number): boolean
	-- a player this server knows has none is answered without a DataStore call (the client asks
	-- every second while it waits for a receipt)
	if self.known[userId] == 0 then
		return false
	end
	local taken, credits = false, 0
	local ok = self:update(userId, function(old: any): any
		local rec = record(old)
		taken, credits = false, rec.credits
		if rec.credits <= 0 then
			return nil
		end
		rec.credits -= 1
		taken, credits = true, rec.credits
		return rec, { userId }
	end)
	if not ok then
		return false
	end
	self.known[userId] = credits
	return taken
end

-- PlayerRemoving: what this server knew of the player may change on another server
function ReviveService:forget(userId: number)
	self.known[userId] = nil
end

-- handle(userId, request): a request of the Revive remote (src/client/Platform/RobuxRevive.luau):
--   { op = "take" } -> { ok = true, taken }
function ReviveService:handle(userId: number, request: any): any
	if type(request) ~= "table" then
		return { ok = false, err = "bad request" }
	end
	if request.op == "take" then
		return { ok = true, taken = self:take(userId) }
	end
	return { ok = false, err = "unknown op" }
end

return ReviveService
