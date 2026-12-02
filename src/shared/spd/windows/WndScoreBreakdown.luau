-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndScoreBreakdown.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `NumberFormat.getInstance(Messages.locale()).format(n)` is `numberFormat(n)`: the pattern
-- "#,##0.###" of an English NumberFormat through Messages.decimalFormat, which formats with the
-- English symbols, as the port has only English text (docs/PORTING.md section 9). The private
-- statSlot and addInfo are methods.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndScoreBreakdown = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndScoreBreakdown", Window)
-- public WndScoreBreakdown(): PixelScene.restoreWindows can make it again
WndScoreBreakdown.__publicNoArgInit = true

local WIDTH = 115

-- NumberFormat.getInstance(Messages.locale()).format(n), for English
local function numberFormat(n: number): string
	return J.Messages.decimalFormat("#,##0.###", n)
end
WndScoreBreakdown.numberFormat = numberFormat

function WndScoreBreakdown:init()
	Window.init(self)
	-- field initializer
	self.GAP = 4

	local Messages, Icons, Statistics, Dungeon = J.Messages, J.Icons, J.Statistics, J.Dungeon

	local title = Class.make(J.IconTitle, Icons.get(Icons.INFO), Messages.get(self, "title"))
	title:setRect(0, 0, WIDTH, 16)
	self:add(title)

	local pos = title:bottom() + 2

	if Dungeon.initialVersion > J.ShatteredPixelDungeon.v1_2_3 then
		pos = self:statSlot(
			self,
			Messages.get(self, "progress_title"),
			numberFormat(Statistics.progressScore),
			pos,
			Statistics.progressScore >= 50000
		)
		pos = self:addInfo(self, Messages.get(self, "progress_desc"), pos)
		pos = self:statSlot(
			self,
			Messages.get(self, "treasure_title"),
			numberFormat(Statistics.treasureScore),
			pos,
			Statistics.treasureScore >= 20000
		)
		pos = self:addInfo(self, Messages.get(self, "treasure_desc"), pos)
		pos = self:statSlot(
			self,
			Messages.get(self, "explore_title"),
			numberFormat(Statistics.exploreScore),
			pos,
			Statistics.exploreScore >= 20000
		)
		pos = self:addInfo(self, Messages.get(self, "explore_desc"), pos)
		pos = self:statSlot(
			self,
			Messages.get(self, "bosses_title"),
			numberFormat(Statistics.totalBossScore),
			pos,
			Statistics.totalBossScore >= 15000
		)
		pos = self:addInfo(self, Messages.get(self, "bosses_desc"), pos)
		pos = self:statSlot(
			self,
			Messages.get(self, "quests_title"),
			numberFormat(Statistics.totalQuestScore),
			pos,
			Statistics.totalQuestScore >= 10000
		)
		pos = self:addInfo(self, Messages.get(self, "quests_desc"), pos)
	else
		pos = self:statSlot(
			self,
			Messages.get(self, "progress_title"),
			numberFormat(Statistics.progressScore),
			pos,
			Statistics.progressScore >= 78000
		)
		pos = self:addInfo(self, Messages.get(self, "progress_desc"), pos)
		pos = self:statSlot(
			self,
			Messages.get(self, "treasure_title"),
			numberFormat(Statistics.treasureScore),
			pos,
			Statistics.treasureScore >= 30000
		)
		pos = self:addInfo(self, Messages.get(self, "treasure_desc_old"), pos)
	end

	if Statistics.winMultiplier > 1 then
		pos = self:statSlot(
			self,
			Messages.get(self, "win_multiplier"),
			Messages.decimalFormat("#.##", Statistics.winMultiplier) .. "x",
			pos,
			false
		)
	end
	if Statistics.chalMultiplier > 1 then
		pos = self:statSlot(
			self,
			Messages.get(self, "challenge_multiplier"),
			Messages.decimalFormat("#.##", Statistics.chalMultiplier) .. "x",
			pos,
			false
		)
	end
	pos = self:statSlot(self, Messages.get(self, "total"), numberFormat(Statistics.totalScore), pos, false)

	if Dungeon.initialVersion <= J.ShatteredPixelDungeon.v1_2_3 then
		pos = self:addInfo(self, Messages.get(self, "old_score_desc"), pos)
	end

	self:resize(WIDTH, Jm.toInt(pos))
end

function WndScoreBreakdown:statSlot(parent: any, label: string, value: string, pos: number, highlight: boolean): number
	local PixelScene = J.PixelScene
	local txt = PixelScene.renderTextBlock(label, 7)
	if highlight then
		txt:hardlight(Window.TITLE_COLOR)
	end
	txt:setPos(0, pos)
	parent:add(txt)

	txt = PixelScene.renderTextBlock(value, 7)
	if highlight then
		txt:hardlight(Window.TITLE_COLOR)
	end
	txt:setPos(f32(WIDTH * f32(0.7)), pos)
	PixelScene.align(txt)
	parent:add(txt)

	return f32(f32(pos + self.GAP) + txt:height())
end

function WndScoreBreakdown:addInfo(parent: any, info: string, pos: number): number
	local txt = J.PixelScene.renderTextBlock(info, 5)
	txt:maxWidth(WIDTH)
	txt:hardlight(0x999999)
	txt:setPos(0, pos - 2)
	parent:add(txt)

	return f32(f32(f32(pos - 2) + self.GAP) + txt:height())
end

return WndScoreBreakdown
