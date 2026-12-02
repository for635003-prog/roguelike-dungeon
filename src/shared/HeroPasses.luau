-- Roguelike Dungeon: the heroes sold as game passes (docs/DECISIONS.md D10, A11; docs/PORTING.md
-- section 9). Not a port of the original, which sells nothing; there a hero is unlocked only by its
-- badge (HeroClass.isUnlocked).
-- GPL-3.0-or-later: see LICENSE.
--
-- One game pass per locked hero and one for all of them. A hero is unlocked when its badge is
-- earned, as in the original, or when its own pass or the bundle is owned. Owning a pass earns no
-- badge: the badge is still earned the original's way.
--
-- No price is written in the game. Roblox's managed pricing may change a pass's price at any time
-- and per player, so the client reads the price it shows from
-- MarketplaceService:GetProductInfo(id, Enum.InfoType.GamePass).PriceInRobux. A pass with id 0 is
-- not made yet, and a pass whose price was never read is not offered: tapping a locked hero with
-- nothing to offer shows the original's message.
--
-- The prices to start the passes at (Creator Hub, then left to managed pricing): 49 R$ a hero,
-- 149 R$ for all heroes.
--
-- The store is the client's (src/client/Platform/HeroPassStore), set as HeroPasses.platform:
--   platform:owns(id) -> boolean   whether the player owns pass `id`, as last read
--   platform:price(id) -> number?  its cached price, nil when not known
--   platform:buy(id, done)         opens the purchase; done(true) on the game's frame once it is owned
-- Without a platform (Lune, a place with no passes) nothing is owned or offered.

local HeroPasses = {}

-- the store's side, set by the client
HeroPasses.platform = nil :: any

-- HeroClass name (HeroClass:name()) -> game pass id; ALL unlocks every hero (0 = not made). Made
-- 2026-12-02 with the original's splash art as icons.
HeroPasses.PASS = {
	MAGE = 2104025304, -- "Mage", starts at 49 R$
	ROGUE = 2104157282, -- "Rogue", starts at 49 R$
	HUNTRESS = 2107786818, -- "Huntress", starts at 49 R$
	DUELIST = 2108254774, -- "Duelist", starts at 49 R$
	CLERIC = 2107570899, -- "Cleric", starts at 49 R$
	ALL = 2105795288, -- "All Heroes", starts at 149 R$
} :: { [string]: number }

-- the heroes a pass is sold for, in the hero select screen's order
HeroPasses.HEROES = { "MAGE", "ROGUE", "HUNTRESS", "DUELIST", "CLERIC" }

-- the price each pass is made with, in Robux (only for whoever makes the passes; the game never
-- shows it)
function HeroPasses.startPrice(key: string): number
	return if key == "ALL" then 149 else 49
end

-- the pass id for a key, 0 when there is none
function HeroPasses.id(key: string): number
	return HeroPasses.PASS[key] or 0
end

local function owns(key: string): boolean
	local p, id = HeroPasses.platform, HeroPasses.id(key)
	return p ~= nil and id ~= 0 and p:owns(id) == true
end

-- whether a pass unlocks this hero (its own or the bundle)
function HeroPasses.unlocks(heroName: string): boolean
	if HeroPasses.PASS[heroName] == nil or heroName == "ALL" then
		return false
	end
	return owns(heroName) or owns("ALL")
end

-- the price a pass is offered at, or nil when it cannot be offered (not made, owned, price unknown)
function HeroPasses.price(key: string): number?
	local p, id = HeroPasses.platform, HeroPasses.id(key)
	if p == nil or id == 0 or p:owns(id) == true then
		return nil
	end
	local price = p:price(id)
	if type(price) ~= "number" or price <= 0 then
		return nil
	end
	return price
end

-- what can be bought for a locked hero: a list of { key, price }, its own pass first, then the
-- bundle; empty when nothing can be offered
function HeroPasses.offers(heroName: string): { { key: string, price: number } }
	local list = {}
	if HeroPasses.PASS[heroName] == nil or heroName == "ALL" or HeroPasses.unlocks(heroName) then
		return list
	end
	for _, key in { heroName, "ALL" } do
		local price = HeroPasses.price(key)
		if price ~= nil then
			table.insert(list, { key = key, price = price })
		end
	end
	return list
end

-- opens the purchase of a pass; done(true) once it is owned
function HeroPasses.buy(key: string, done: (boolean) -> ())
	local p, id = HeroPasses.platform, HeroPasses.id(key)
	if p == nil or id == 0 then
		done(false)
		return
	end
	p:buy(id, done)
end

return HeroPasses
