-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/journal/Document.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The guide and lore documents and the state of each page, saved in journal.dat. Each method
-- that takes a page name or a page index is one function, told apart by the argument's type.
--
-- The constructors take ItemSpriteSheet and Icons constants, which belong to the sprite and
-- interface packages. A document keeps the constant's name instead (`_pageSprite` for an
-- ItemSpriteSheet field, `_pageIcon` for an Icons constant) and looks it up when its sprite is
-- asked for, so this enum loads before those classes are ported. The field pageSprite shares its
-- name with the method pageSprite(), so it is `_pageSprite` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Document = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.journal.Document", {
	{ "ADVENTURERS_GUIDE", "sprite", "GUIDE_PAGE", false },
	{ "ALCHEMY_GUIDE", "sprite", "ALCH_PAGE", false },

	{ "INTROS", "icon", "STAIRS", true },
	{ "SEWERS_GUARD", "sprite", "SEWER_PAGE", true },
	{ "PRISON_WARDEN", "sprite", "PRISON_PAGE", true },
	{ "CAVES_EXPLORER", "sprite", "CAVES_PAGE", true },
	{ "CITY_WARLOCK", "sprite", "CITY_PAGE", true },
	{ "HALLS_KING", "sprite", "HALLS_PAGE", true },
}, function(self, kind: string, constant: string, lore: boolean)
	-- Document(int sprite, boolean lore) and Document(Icons icon, boolean lore)
	if kind == "sprite" then
		self._pageIcon = nil
		self._pageSprite = constant
	else
		self._pageIcon = constant
		self._pageSprite = nil
	end
	self.loreDocument = lore
	-- private LinkedHashMap<String, Integer> pagesStates: made in __clinit
	self.pagesStates = nil :: any
end)

Document.NOT_FOUND = 0
Document.FOUND = 1
Document.READ = 2

local NOT_FOUND, FOUND, READ = Document.NOT_FOUND, Document.FOUND, Document.READ

-- pagesStates.keySet().toArray(new String[0])[pageIdx]
local function pageAt(self: any, pageIdx: number): string
	local keys = self.pagesStates:keySet()
	if pageIdx < 0 or pageIdx >= keys:size() then
		J.Jm.throw("ArrayIndexOutOfBoundsException", "Index " .. pageIdx .. " out of bounds for length " .. keys:size())
	end
	return keys:get(pageIdx)
end

-- findPage(String page) and findPage(int pageIdx)
function Document:findPage(page: any): boolean
	if type(page) == "number" then
		return self:findPage(pageAt(self, page))
	end
	if self.pagesStates:containsKey(page) and self.pagesStates:get(page) == NOT_FOUND then
		self.pagesStates:put(page, FOUND)
		J.Journal.saveNeeded = true
		J.Badges.validateCatalogBadges()
		return true
	end
	return false
end

function Document:deletePage(page: any): boolean
	if type(page) == "number" then
		return self:deletePage(pageAt(self, page))
	end
	if self.pagesStates:containsKey(page) and self.pagesStates:get(page) ~= NOT_FOUND then
		self.pagesStates:put(page, NOT_FOUND)
		J.Journal.saveNeeded = true
		return true
	end
	return false
end

function Document:unreadPage(page: any): boolean
	if type(page) == "number" then
		-- the original's unreadPage(int) deletes the page
		return self:deletePage(pageAt(self, page))
	end
	if self.pagesStates:containsKey(page) and self.pagesStates:get(page) == READ then
		self.pagesStates:put(page, FOUND)
		J.Journal.saveNeeded = true
		return true
	end
	return false
end

function Document:isPageFound(page: any): boolean
	if type(page) == "number" then
		return self:isPageFound(pageAt(self, page))
	end
	return self.pagesStates:containsKey(page) and self.pagesStates:get(page) > NOT_FOUND
end

function Document:anyPagesFound(): boolean
	for _, val in self.pagesStates:values() do
		if val ~= NOT_FOUND then
			return true
		end
	end
	return false
end

function Document:allPagesFound(): boolean
	for _, val in self.pagesStates:values() do
		if val == NOT_FOUND then
			return false
		end
	end
	return true
end

function Document:readPage(page: any): boolean
	if type(page) == "number" then
		return self:readPage(pageAt(self, page))
	end
	if self.pagesStates:containsKey(page) then
		self.pagesStates:put(page, READ)
		J.Journal.saveNeeded = true
		J.Badges.validateCatalogBadges()
		return true
	end
	return false
end

function Document:isPageRead(page: any): boolean
	if type(page) == "number" then
		return self:isPageRead(pageAt(self, page))
	end
	return self.pagesStates:containsKey(page) and self.pagesStates:get(page) == READ
end

function Document:pageNames(): any
	return self.pagesStates:keySet()
end

function Document:pageIdx(name: string): number
	local i = 0
	for _, page in self.pagesStates:keySet() do
		if page == name then
			return i
		end
		i += 1
	end
	return -1
end

-- pageSprite() and pageSprite(page)
function Document:pageSprite(page: string?): any
	if page == nil then
		return self:pageSprite("")
	end
	if page == "" or not self:isPageFound(page) or self ~= Document.ADVENTURERS_GUIDE then
		if self._pageIcon ~= nil then
			local Icons = J.Icons
			return Icons.get(Icons[self._pageIcon])
		else
			return Class.make(J.ItemSprite, J.ItemSpriteSheet[self._pageSprite])
		end
	else
		local Icons = J.Icons
		local ItemSprite = J.ItemSprite
		local ItemSpriteSheet = J.ItemSpriteSheet
		--special per-page visuals for guidebook
		if page == "Examining" then
			return Icons.get(Icons.MAGNIFY)
		elseif page == "Surprise_Attacks" then
			return Icons.get(Icons.SNAKE)
		elseif page == "Identifying" then
			return Class.make(ItemSprite, Class.make(J.ScrollOfIdentify))
		elseif page == "Food" then
			return Class.make(ItemSprite, ItemSpriteSheet.PASTY)
		elseif page == "Alchemy" then
			return Class.make(ItemSprite, ItemSpriteSheet.TRINKET_CATA)
		elseif page == "Dieing" then
			return Class.make(ItemSprite, ItemSpriteSheet.TOMB)
		elseif page == Document.GUIDE_SEARCHING then
			return Icons.get(Icons.MAGNIFY)
		elseif page == "Strength" then
			return Class.make(ItemSprite, ItemSpriteSheet.GREATAXE)
		elseif page == "Upgrades" then
			return Class.make(ItemSprite, ItemSpriteSheet.RING_EMERALD)
		elseif page == "Looting" then
			return Class.make(ItemSprite, ItemSpriteSheet.CRYSTAL_KEY)
		elseif page == "Levelling" then
			return Icons.get(Icons.TALENT)
		elseif page == "Positioning" then
			return Class.make(ItemSprite, ItemSpriteSheet.SPIRIT_BOW)
		elseif page == "Magic" then
			return Class.make(ItemSprite, ItemSpriteSheet.WAND_FIREBOLT)
		else
			-- Document.GUIDE_INTRO, and the default
			return Class.make(ItemSprite, ItemSpriteSheet.MASTERY)
		end
	end
end

function Document:isLoreDoc(): boolean
	return self.loreDocument
end

function Document:title(): string
	return J.Messages.get(self, self:name() .. ".title")
end

function Document:discoverHint(): string
	return J.Messages.get(self, self:name() .. ".discover_hint")
end

function Document:pageTitle(page: any): string
	if type(page) == "number" then
		return self:pageTitle(pageAt(self, page))
	end
	return J.Messages.get(self, self:name() .. "." .. page .. ".title")
end

function Document:pageBody(page: any): string
	if type(page) == "number" then
		return self:pageBody(pageAt(self, page))
	end
	return J.Messages.get(self, self:name() .. "." .. page .. ".body")
end

Document.GUIDE_INTRO = "Intro"
Document.GUIDE_EXAMINING = "Examining"
Document.GUIDE_SURPRISE_ATKS = "Surprise_Attacks"
Document.GUIDE_IDING = "Identifying"
Document.GUIDE_FOOD = "Food"
Document.GUIDE_ALCHEMY = "Alchemy"
Document.GUIDE_DIEING = "Dieing"

Document.GUIDE_SEARCHING = "Searching"

Document.KING_ATTRITION = "attrition"

--pages and default states
function Document.__clinit()
	-- the field initializer of pagesStates, which runs before the static block
	for _, doc in Document.values() do
		doc.pagesStates = Class.make(J.LinkedHashMap)
	end

	local isDebug = J.DeviceCompat.isDebug()
	local d = if isDebug then READ else NOT_FOUND
	local ADVENTURERS_GUIDE = Document.ADVENTURERS_GUIDE.pagesStates
	--hero gets these when guidebook is collected
	ADVENTURERS_GUIDE:put(Document.GUIDE_INTRO, d)
	ADVENTURERS_GUIDE:put(Document.GUIDE_EXAMINING, d)
	ADVENTURERS_GUIDE:put(Document.GUIDE_SURPRISE_ATKS, d)
	ADVENTURERS_GUIDE:put(Document.GUIDE_IDING, d)
	ADVENTURERS_GUIDE:put(Document.GUIDE_FOOD, d)
	ADVENTURERS_GUIDE:put(Document.GUIDE_ALCHEMY, d)
	ADVENTURERS_GUIDE:put(Document.GUIDE_DIEING, d)
	--given in sewers
	ADVENTURERS_GUIDE:put(Document.GUIDE_SEARCHING, d)
	ADVENTURERS_GUIDE:put("Strength", d)
	ADVENTURERS_GUIDE:put("Upgrades", d)
	ADVENTURERS_GUIDE:put("Looting", d)
	ADVENTURERS_GUIDE:put("Levelling", d)
	ADVENTURERS_GUIDE:put("Positioning", d)
	ADVENTURERS_GUIDE:put("Magic", d)

	local ALCHEMY_GUIDE = Document.ALCHEMY_GUIDE.pagesStates
	--given in sewers
	ALCHEMY_GUIDE:put("Potions", d)
	ALCHEMY_GUIDE:put("Stones", d)
	ALCHEMY_GUIDE:put("Energy_Food", d)
	ALCHEMY_GUIDE:put("Exotic_Potions", d)
	ALCHEMY_GUIDE:put("Exotic_Scrolls", d)
	--given in prison
	ALCHEMY_GUIDE:put("Bombs", d)
	ALCHEMY_GUIDE:put("Weapons", d)
	ALCHEMY_GUIDE:put("Brews_Elixirs", d)
	ALCHEMY_GUIDE:put("Spells", d)

	local INTROS = Document.INTROS.pagesStates
	INTROS:put("Dungeon", READ)
	INTROS:put("Sewers", d)
	INTROS:put("Prison", d)
	INTROS:put("Caves", d)
	INTROS:put("City", d)
	INTROS:put("Halls", d)

	local SEWERS_GUARD = Document.SEWERS_GUARD.pagesStates
	SEWERS_GUARD:put("new_position", d)
	SEWERS_GUARD:put("dangerous", d)
	SEWERS_GUARD:put("crabs", d)
	SEWERS_GUARD:put("guild", d)
	SEWERS_GUARD:put("lost", d)
	SEWERS_GUARD:put("not_worth", d)

	local PRISON_WARDEN = Document.PRISON_WARDEN.pagesStates
	PRISON_WARDEN:put("journal", d)
	PRISON_WARDEN:put("recruits", d)
	PRISON_WARDEN:put("mines", d)
	PRISON_WARDEN:put("rotberry", d)
	PRISON_WARDEN:put("no_support", d)
	PRISON_WARDEN:put("letter", d)

	local CAVES_EXPLORER = Document.CAVES_EXPLORER.pagesStates
	CAVES_EXPLORER:put("expedition", d)
	CAVES_EXPLORER:put("gold", d)
	CAVES_EXPLORER:put("troll", d)
	CAVES_EXPLORER:put("city", d)
	CAVES_EXPLORER:put("alive", d)
	CAVES_EXPLORER:put("report", d)

	local CITY_WARLOCK = Document.CITY_WARLOCK.pagesStates
	CITY_WARLOCK:put("old_king", d)
	CITY_WARLOCK:put("resistance", d)
	CITY_WARLOCK:put("failure", d)
	CITY_WARLOCK:put("more_powerful", d)
	CITY_WARLOCK:put("new_power", d)
	CITY_WARLOCK:put("seen_it", d)

	local HALLS_KING = Document.HALLS_KING.pagesStates
	HALLS_KING:put("Rejection", d)
	HALLS_KING:put("amulet", d)
	HALLS_KING:put("ritual", d)
	HALLS_KING:put("new_king", d)
	HALLS_KING:put("thing", d)
	HALLS_KING:put(Document.KING_ATTRITION, if isDebug then NOT_FOUND else NOT_FOUND)
end

local DOCUMENTS = "documents"

function Document.store(bundle: any)
	local Bundle = J.Bundle
	local docsBundle = Class.make(Bundle)

	for _, doc in Document.values() do
		local pagesBundle = Class.make(Bundle)
		local empty = true
		for _, page in doc:pageNames() do
			if doc.pagesStates:get(page) ~= NOT_FOUND then
				pagesBundle:put(page, doc.pagesStates:get(page))
				empty = false
			end
		end
		if not empty then
			docsBundle:put(doc:name(), pagesBundle)
		end
	end

	bundle:put(DOCUMENTS, docsBundle)
end

function Document.restore(bundle: any)
	if not bundle:contains(DOCUMENTS) then
		return
	end

	local docsBundle = bundle:getBundle(DOCUMENTS)

	for _, doc in Document.values() do
		if docsBundle:contains(doc:name()) then
			local pagesBundle = docsBundle:getBundle(doc:name())

			for _, page in doc:pageNames() do
				if pagesBundle:contains(page) then
					doc.pagesStates:put(page, pagesBundle:getInt(page))
				end
			end
		end
	end
end

function Document.unload()
	for _, doc in Document.values() do
		for _, page in doc.pagesStates:keySet() do
			doc.pagesStates:put(page, NOT_FOUND)
		end
	end
end

return Document
