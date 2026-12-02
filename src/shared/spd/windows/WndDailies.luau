-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndDailies.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `new SimpleDateFormat("yyyy-MM-dd", Locale.ROOT)` in UTC is `formatDate`, the proleptic
-- Gregorian date of the milliseconds: the daily seeds are days from 1970 on, and a replay's,
-- shifted down by DungeonSeed.TOTAL_SEEDS, falls in the 19th century, after Java's calendar has
-- switched to the Gregorian one. `NumberFormat.getInstance(Messages.locale())` is WndScoreBreakdown.numberFormat.
-- The anonymous IconButtons are IconButtons with their overrides assigned; IconButton's field
-- `icon` is `_icon`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndDailies = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndDailies", Window)
-- public WndDailies(): PixelScene.restoreWindows can make it again
WndDailies.__publicNoArgInit = true

local WIDTH = 115
local HEIGHT = 144

-- the UTC day of a time in milliseconds since the epoch, as yyyy-MM-dd (days_from_civil inverted)
local function formatDate(ms: number): string
	local z = math.floor(ms / 86400000) + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local d = doy - (153 * mp + 2) // 5 + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	if m <= 2 then
		y += 1
	end
	return string.format("%04d-%02d-%02d", y, m, d)
end
WndDailies.formatDate = formatDate

function WndDailies:init()
	Window.init(self)

	local Messages, PixelScene, Icons, Rankings = J.Messages, J.PixelScene, J.Icons, J.Rankings
	local ShatteredPixelDungeon = J.ShatteredPixelDungeon

	self:resize(WIDTH, HEIGHT)

	local pane = Class.make(J.ScrollPane, Class.make(J.Component))
	self:add(pane)
	pane:setRect(0, 0, WIDTH, HEIGHT)

	local content = pane:content()

	local title = Class.make(J.IconTitle, Icons.CALENDAR:get(), Messages.get(self, "title"))
	title.imIcon:hardlight(0.5, 1, 2)
	title:setRect(0, 0, WIDTH, 0)
	title:setPos(0, 0)
	content:add(title)

	if Rankings.INSTANCE.latestDailyReplay ~= nil then
		local IconButton = J.IconButton
		local replayInfo = Class.make(IconButton, Icons.get(Icons.CALENDAR))
		replayInfo.onClick = function(_b: any)
			ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndRanking, Rankings.INSTANCE.latestDailyReplay))
		end
		replayInfo.onPointerUp = function(b: any)
			IconButton.onPointerUp(b)
			b._icon:hardlight(1, 0.5, 2)
		end
		replayInfo:icon():hardlight(1, 0.5, 2)
		replayInfo:setRect(WIDTH - 16, 0, 16, 16)
		self:add(replayInfo)
	end

	local top = Jm.toInt(title:bottom()) + 3

	local day = PixelScene.renderTextBlock(Messages.get(self, "date"), 7)
	day:hardlight(Window.TITLE_COLOR)
	day:setPos(0, top)
	content:add(day)

	local score = PixelScene.renderTextBlock(Messages.get(self, "score"), 7)
	score:hardlight(Window.TITLE_COLOR)
	score:setPos(f32(WIDTH - score:width()), top)
	content:add(score)

	top = Jm.toInt(score:bottom()) + 6

	local num = J.WndScoreBreakdown.numberFormat

	--reverse order so that latest dailies are on top
	local dates = Class.make(J.ArrayList, Rankings.INSTANCE.dailyScoreHistory:keySet())
	J.Collections.reverse(dates)

	local first = Rankings.INSTANCE.latestDaily ~= nil
	for _, l in dates do
		if first then
			top += 2
		end

		local sep = Class.make(J.ColorBlock, WIDTH, 1, 0xFF000000)
		sep.y = top - 3 - (if first then 2 else 0)
		content:add(sep)

		day = PixelScene.renderTextBlock(formatDate(J.Long.toNumber(J.Long.unbox(l))), 7)
		day:setPos(0, top)
		content:add(day)

		if first then
			local latestInfo = Class.make(J.IconButton, Icons.INFO:get())
			latestInfo.onClick = function(_b: any)
				ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndRanking, Rankings.INSTANCE.latestDaily))
			end
			latestInfo:setRect(f32(day:right() + 2), top - 5, 16, 16)
			content:add(latestInfo)
		end

		score = PixelScene.renderTextBlock(num(Rankings.INSTANCE.dailyScoreHistory:get(l)), 7)
		score:setPos(f32(WIDTH - score:width()), top)
		content:add(score)

		top = Jm.toInt(day:bottom()) + 6
		if first then
			top += 2
			first = false
		end
	end

	content:setRect(0, 0, WIDTH, top)
	pane:setRect(0, 0, WIDTH, HEIGHT)
end

return WndDailies
