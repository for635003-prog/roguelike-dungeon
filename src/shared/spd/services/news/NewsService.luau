-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- services/src/main/java/com/shatteredpixel/shatteredpixeldungeon/services/news/NewsService.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Abstract: a platform that can fetch news extends it and sets News.service. The callback is a
-- table with onArticlesFound(articles) and onConnectionFailed().

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local NewsService = Class.new("com.shatteredpixel.shatteredpixeldungeon.services.news.NewsService")

NewsService.NewsResultCallback =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.services.news.NewsService$NewsResultCallback")

-- abstract
function NewsService:checkForArticles(_useMetered: boolean, _forceHTTPS: boolean, _callback: any)
	error("NewsService.checkForArticles is abstract", 2)
end

return NewsService
