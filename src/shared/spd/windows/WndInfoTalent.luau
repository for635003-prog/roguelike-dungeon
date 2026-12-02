-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoTalent.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static abstract TalentButtonCallback (a Callback with a prompt) is
-- `WndInfoTalent.TalentButtonCallback`, a class whose objects get `call` and `prompt` assigned
-- (TalentButton makes them so); `call()` is called as a method. The anonymous RedButton is a
-- RedButton with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndInfoTalent = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoTalent", Window)

local GAP = 2

local WIDTH_MIN = 120
local WIDTH_MAX = 220

function WndInfoTalent:init(talent: any, points: number, buttonCallback: any?)
	Window.init(self)

	local Messages, PixelScene, Dungeon = J.Messages, J.PixelScene, J.Dungeon
	local width = WIDTH_MIN

	local titlebar = Class.make(J.IconTitle)

	titlebar:icon(Class.make(J.TalentIcon, talent))
	local title = Messages.titleCase(talent:title())
	if points > 0 then
		title ..= " +" .. points
	end
	titlebar:label(title, Window.TITLE_COLOR)
	titlebar:setRect(0, 0, width, 0)
	self:add(titlebar)

	local metaDesc = (buttonCallback ~= nil and buttonCallback:metamorphDesc())
		or (Dungeon.hero ~= nil and Dungeon.hero.metamorphedTalents:containsValue(talent))

	local txtInfo = PixelScene.renderTextBlock(talent:desc(metaDesc), 6)
	txtInfo:maxWidth(width)
	txtInfo:setPos(titlebar:left(), Jm.f32(titlebar:bottom() + 2 * GAP))
	self:add(txtInfo)

	while PixelScene.landscape() and txtInfo:height() > 120 and width < WIDTH_MAX do
		width += 20
		txtInfo:maxWidth(width)
	end

	titlebar:setRect(0, 0, width, 0)

	self:resize(width, Jm.toInt(txtInfo:bottom() + GAP))

	if buttonCallback ~= nil then
		local wnd = self
		local RedButton = J.RedButton
		local button = Class.make(RedButton, buttonCallback:prompt())
		function button.onClick(btn: any)
			RedButton.onClick(btn)
			wnd:hide()
			buttonCallback:call()
		end
		button:icon(J.Icons.get(J.Icons.TALENT))
		button:setRect(0, Jm.f32(txtInfo:bottom() + 2 * GAP), width, 18)
		self:add(button)
		self:resize(width, Jm.toInt(button:bottom()) + 1)
	end
end

local TalentButtonCallback =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoTalent$TalentButtonCallback")
WndInfoTalent.TalentButtonCallback = TalentButtonCallback

function TalentButtonCallback:init() end

-- abstract String prompt(); call() from Callback

function TalentButtonCallback:metamorphDesc(): boolean
	return false
end

return WndInfoTalent
