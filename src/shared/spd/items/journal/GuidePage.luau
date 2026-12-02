-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/journal/GuidePage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local DocumentPage = J.DocumentPage
local GuidePage = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.journal.GuidePage", DocumentPage)

function GuidePage:init()
	DocumentPage.init(self)
	self._image = J.ItemSpriteSheet.GUIDE_PAGE or 0
end

function GuidePage:document(): any
	return J.Document.ADVENTURERS_GUIDE
end

function GuidePage:desc(): string
	return J.Messages.get(self, "desc", self:document():pageTitle(self:page()))
end

return GuidePage
