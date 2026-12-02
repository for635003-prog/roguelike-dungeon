-- Roguelike Dungeon: the developer products this game sells (docs/DECISIONS.md D9). Not a port of
-- the original, which sells nothing in the game.
-- GPL-3.0-or-later: see LICENSE.
--
-- A revive for Robux: the n-th revive of a run is the product of step n (REVIVE[n]); a step past
-- the last uses the last one's product. One credit per purchase, whatever the step: the step only
-- picks the price the player is shown and charged.
--
-- No price is written in the game. Roblox's managed pricing (price optimization and regional
-- pricing) may change a product's price at any time and per player, so the client reads the price
-- it shows from MarketplaceService:GetProductInfo(id, Enum.InfoType.Product).PriceInRobux
-- (src/client/Platform/RobuxRevive). An id of 0 is a product not made yet: its step is not
-- offered, and a death goes on as the original's.
--
-- The prices to start the products at (Creator Hub, then left to managed pricing):
--   step n = 25 * n Robux: 25, 50, 75, 100, 125, 150, 175, 200, 225, 250.

local Products = {}

-- revive step (1..STEPS) -> developer product id (made 2026-12-02 with an ankh icon; 0 = not made)
Products.REVIVE = {
	[1] = 3738391680, -- "Revive 1", starts at 25 R$
	[2] = 3738391746, -- "Revive 2", starts at 50 R$
	[3] = 3738391761, -- "Revive 3", starts at 75 R$
	[4] = 3738391778, -- "Revive 4", starts at 100 R$
	[5] = 3738391790, -- "Revive 5", starts at 125 R$
	[6] = 3738391799, -- "Revive 6", starts at 150 R$
	[7] = 3738391811, -- "Revive 7", starts at 175 R$
	[8] = 3738391824, -- "Revive 8", starts at 200 R$
	[9] = 3738391845, -- "Revive 9", starts at 225 R$
	[10] = 3738391856, -- "Revive 10" and every revive after it, starts at 250 R$
} :: { [number]: number }

Products.STEPS = 10

-- the price each step's product is made with, in Robux (only for whoever makes the products; the
-- game never shows it)
function Products.startPrice(step: number): number
	return 25 * step
end

-- the step whose product sells the n-th revive of a run (1-based): steps past the last use the last
function Products.reviveStep(n: number): number
	return math.clamp(math.floor(n), 1, Products.STEPS)
end

-- the developer product id of the n-th revive of a run, 0 when it is not made yet
function Products.reviveProduct(n: number): number
	return Products.REVIVE[Products.reviveStep(n)] or 0
end

-- whether a developer product id is one of the revives (a receipt for anything else is not ours)
function Products.isRevive(id: any): boolean
	if type(id) ~= "number" or id == 0 then
		return false
	end
	for _, p in Products.REVIVE do
		if p == id then
			return true
		end
	end
	return false
end

return Products
