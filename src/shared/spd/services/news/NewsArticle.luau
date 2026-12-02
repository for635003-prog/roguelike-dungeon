-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- services/src/main/java/com/shatteredpixel/shatteredpixeldungeon/services/news/NewsArticle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `date` is java.util.Date's time in milliseconds (a long below 2^53, a plain number); `after` is
-- `>` on it (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NewsArticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.services.news.NewsArticle")

function NewsArticle:init()
	self.title = nil
	self.date = nil
	self.summary = nil

	self.URL = nil

	-- the icon is stored as a string here so it can be decoded to an image later
	-- See News.java for supported formats
	self.icon = nil
end

return NewsArticle
