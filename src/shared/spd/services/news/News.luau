-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/services/news/News.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- With no service (Roblox has no news feed) supportsNews() is false and nothing is ever fetched:
-- the original's offline path. A java.util.Date is its time in milliseconds (NewsArticle); `new
-- Date()` is os.time() in milliseconds. Gdx.app's Android version check has no Roblox case:
-- HTTPS is always asked for. `parseArticleDate` reads the date in UTC, where the original uses
-- the device's time zone.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local News = Class.new("com.shatteredpixel.shatteredpixeldungeon.services.news.News")

News.service = nil :: any

function News.supportsNews(): boolean
	return News.service ~= nil
end

local lastCheck: number? = nil
local CHECK_DELAY = 1000 * 60 * 60 -- 1 hour

local articles: any = nil

function News.checkForNews()
	if not News.supportsNews() then
		return
	end
	if lastCheck ~= nil and (os.time() * 1000 - lastCheck) < CHECK_DELAY then
		return
	end

	local useHTTPS = true
	News.service:checkForArticles(not J.SPDSettings.WiFi(), useHTTPS, {
		onArticlesFound = function(_cb: any, found: any)
			lastCheck = os.time() * 1000
			articles = found
		end,
		onConnectionFailed = function(_cb: any)
			lastCheck = nil
			articles = nil
		end,
	})
end

function News.articlesAvailable(): boolean
	return articles ~= nil and not articles:isEmpty()
end

function News.articles(): any
	return Class.make(J.ArrayList, articles)
end

function News.unreadArticles(lastRead: number): number
	local unread = 0
	if articles ~= nil then
		for _, article in articles do
			if article.date > lastRead then
				unread += 1
			end
		end
	end
	return unread
end

function News.clearArticles()
	articles = nil
	lastCheck = nil
end

local function parseInt(s: string): number
	local n = tonumber(s)
	if n == nil or n ~= math.floor(n) or string.find(s, "^%s") or string.find(s, "%s$") then
		J.Jm.throw("NumberFormatException", 'For input string: "' .. s .. '"')
	end
	return n :: number
end

function News.parseArticleIcon(article: any): any
	local Icons = J.Icons
	local ok, result = pcall(function()
		local icon = article.icon
		if icon == nil then
			J.Jm.throw("NullPointerException", "icon")
		end
		-- recognized formats are:
		-- "ICON: <name of enum constant in Icons.java>"
		if string.sub(icon, 1, 6) == "ICON: " then
			local name = string.gsub(icon, "ICON: ", "")
			return Icons.get(Icons.valueOf(name))
		-- "ITEM: <integer constant corresponding to values in ItemSpriteSheet.java>"
		elseif string.sub(icon, 1, 6) == "ITEM: " then
			local n = string.gsub(icon, "ITEM: ", "")
			return Class.make(J.ItemSprite, parseInt(n))
		-- "<asset filename>, <tx left>, <tx top>, <width>, <height>"
		else
			local split = string.split(icon, ", ")
			return Class.make(
				J.Image,
				split[1],
				parseInt(split[2]),
				parseInt(split[3]),
				parseInt(split[4]),
				parseInt(split[5])
			)
		end
	end)
	if ok then
		return result
	end
	-- if we run into any formatting errors (or icon is null), default to the news icon
	if article.icon ~= nil then
		J.ShatteredPixelDungeon.reportException(result)
	end
	return Icons.get(Icons.NEWS)
end

function News.parseArticleDate(article: any): string
	local t = os.date("!*t", article.date // 1000) :: any
	return t.year .. "-" .. string.format("%02d", t.month) .. "-" .. string.format("%02d", t.day)
end

return News
