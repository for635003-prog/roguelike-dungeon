-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/journal/RegionLorePage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- RegionLorePage holds only static nested classes, one DocumentPage per region (section 1: they
-- live in this module as its fields).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local DocumentPage = J.DocumentPage

local P = "com.shatteredpixel.shatteredpixeldungeon.items.journal.RegionLorePage"
local RegionLorePage = Class.new(P)

function RegionLorePage.pageForDoc(doc: any): any
	local Document = J.Document
	if doc == Document.PRISON_WARDEN then
		return Class.make(RegionLorePage.Prison)
	elseif doc == Document.CAVES_EXPLORER then
		return Class.make(RegionLorePage.Caves)
	elseif doc == Document.CITY_WARLOCK then
		return Class.make(RegionLorePage.City)
	elseif doc == Document.HALLS_KING then
		return Class.make(RegionLorePage.Halls)
	else
		-- case SEWERS_GUARD: default:
		return Class.make(RegionLorePage.Sewers)
	end
end

-- ---------- Sewers ----------

local Sewers = Class.new(P .. "$Sewers", DocumentPage)
RegionLorePage.Sewers = Sewers

function Sewers:init()
	DocumentPage.init(self)
	self._image = J.ItemSpriteSheet.SEWER_PAGE or 0
end

function Sewers:document(): any
	return J.Document.SEWERS_GUARD
end

-- ---------- Prison ----------

local Prison = Class.new(P .. "$Prison", DocumentPage)
RegionLorePage.Prison = Prison

function Prison:init()
	DocumentPage.init(self)
	self._image = J.ItemSpriteSheet.PRISON_PAGE or 0
end

function Prison:document(): any
	return J.Document.PRISON_WARDEN
end

-- ---------- Caves ----------

local Caves = Class.new(P .. "$Caves", DocumentPage)
RegionLorePage.Caves = Caves

function Caves:init()
	DocumentPage.init(self)
	self._image = J.ItemSpriteSheet.CAVES_PAGE or 0
end

function Caves:document(): any
	return J.Document.CAVES_EXPLORER
end

-- ---------- City ----------

local City = Class.new(P .. "$City", DocumentPage)
RegionLorePage.City = City

function City:init()
	DocumentPage.init(self)
	self._image = J.ItemSpriteSheet.CITY_PAGE or 0
end

function City:document(): any
	return J.Document.CITY_WARLOCK
end

-- ---------- Halls ----------

local Halls = Class.new(P .. "$Halls", DocumentPage)
RegionLorePage.Halls = Halls

function Halls:init()
	DocumentPage.init(self)
	self._image = J.ItemSpriteSheet.HALLS_PAGE or 0
end

function Halls:document(): any
	return J.Document.HALLS_KING
end

return RegionLorePage
