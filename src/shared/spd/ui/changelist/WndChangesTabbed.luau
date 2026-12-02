-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/changelist/WndChangesTabbed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The messages (Java's String... varargs) are given as arguments or as one JArray. The anonymous
-- PointerArea and LabeledTabs are instances with their overriding methods assigned; the private
-- numToNumeral is a method.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local WndTabbed = J.WndTabbed
local WndChangesTabbed = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.changelist.WndChangesTabbed", WndTabbed)

WndChangesTabbed.WIDTH_MIN = 120
WndChangesTabbed.WIDTH_MAX = 220
WndChangesTabbed.GAP = 2

-- WndChangesTabbed(Image icon, String title, String... messages)
function WndChangesTabbed:init(icon: any, title: string, ...: any)
	local messages = ...
	if not J.JArray.isArray(messages) then
		messages = J.JArray.of(...)
	end

	WndTabbed.init(self)
	self.texts = Class.make(J.ArrayList)

	local PixelScene = J.PixelScene
	local GAP = WndChangesTabbed.GAP
	local width = WndChangesTabbed.WIDTH_MIN

	local uiCamera = PixelScene.uiCamera
	local wnd = self
	local blocker = Class.make(J.PointerArea, 0, 0, uiCamera.width, uiCamera.height)
	blocker.onClick = function(_self: any, _event: any)
		wnd:onBackPressed()
	end
	blocker._camera = uiCamera
	self:add(blocker)

	local titlebar = Class.make(J.IconTitle, icon, title)
	titlebar:setRect(0, 0, width, 0)
	self:add(titlebar)

	local largest = nil
	for i = 0, messages.length - 1 do
		local text = PixelScene.renderTextBlock(6)
		text:text(messages[i], width)
		text:setPos(titlebar:left(), titlebar:bottom() + 2 * GAP)
		self:add(text)
		self.texts:add(text)

		if largest == nil or text:height() > largest:height() then
			largest = text
		end

		local finalI = i
		local tab = Class.make(WndTabbed.LabeledTab, self, self:numToNumeral(finalI + 1))
		tab.select = function(t: any, value: boolean)
			WndTabbed.LabeledTab.select(t, value)
			wnd.texts:get(finalI).visible = value
		end
		self:add(tab)
	end

	while
		PixelScene.landscape()
		and largest:bottom() > (PixelScene.MIN_HEIGHT_L - 20)
		and width < WndChangesTabbed.WIDTH_MAX
	do
		width += 20
		titlebar:setRect(0, 0, width, 0)

		largest = nil
		for _, text in self.texts do
			text:setPos(titlebar:left(), titlebar:bottom() + 2 * GAP)
			text:maxWidth(width)
			if largest == nil or text:height() > largest:height() then
				largest = text
			end
		end
	end

	self:bringToFront(titlebar)

	self:resize(width, Jm.toInt(largest:bottom()) + 2)

	self:layoutTabs()
	self:select(0)
end

function WndChangesTabbed:numToNumeral(num: number): string
	if num == 1 then
		return "I"
	elseif num == 2 then
		return "II"
	elseif num == 3 then
		return "III"
	elseif num == 4 then
		return "IV"
	elseif num == 5 then
		return "V"
	elseif num == 6 then
		return "VI"
	elseif num == 7 then
		return "VII"
	elseif num == 8 then
		return "VIII"
	elseif num == 9 then
		return "IX"
	elseif num == 10 then
		return "X"
	else
		return tostring(num)
	end
end

return WndChangesTabbed
