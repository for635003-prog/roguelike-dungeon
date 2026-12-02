-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndSupportPrompt.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `ShatteredPixelDungeon.platform` is Game's static `platform`. The anonymous
-- RedButtons are RedButtons with onClick assigned; `WndSupportPrompt.super.hide()` is Window's.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndSupportPrompt = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSupportPrompt", Window)
-- public WndSupportPrompt(): PixelScene.restoreWindows can make it again
WndSupportPrompt.__publicNoArgInit = true

WndSupportPrompt.WIDTH_P = 120
WndSupportPrompt.WIDTH_L = 200

local function supporter(key: string): string
	return J.Messages.get(J.SupporterScene, key)
end

function WndSupportPrompt:init()
	Window.init(self)

	local PixelScene, Messages, Icons, RedButton = J.PixelScene, J.Messages, J.Icons, J.RedButton
	local wnd = self

	local width = if PixelScene.landscape() then WndSupportPrompt.WIDTH_L else WndSupportPrompt.WIDTH_P

	local title = Class.make(J.IconTitle, Icons.get(Icons.SHPX), Messages.get(WndSupportPrompt, "title"))
	title:setRect(0, 0, width, 0)
	self:add(title)

	local message = Messages.get(WndSupportPrompt, "intro")
	message ..= "\n\n" .. supporter("patreon_msg")
	if Messages.lang() ~= J.Languages.ENGLISH then
		message ..= "\n" .. supporter("patreon_english")
	end
	message ..= "\n- Evan"

	local text = PixelScene.renderTextBlock(6)
	text:text(message, width)
	text:setPos(title:left(), title:bottom() + 4)
	self:add(text)

	local link = Class.make(RedButton, supporter("supporter_link"))
	function link.onClick(btn: any)
		RedButton.onClick(btn)
		local url = "https://www.patreon.com/ShatteredPixel"
		--tracking codes, so that the website knows where this pageview came from
		url ..= "?utm_source=shatteredpd"
		url ..= "&utm_medium=supporter_prompt"
		url ..= "&utm_campaign=ingame_link"
		J.Game.platform:openURI(url)
		J.SPDSettings.supportNagged(true)
		Window.hide(wnd)
	end
	link:setRect(0, text:bottom() + 4, width, 18)
	self:add(link)

	local close = Class.make(RedButton, Messages.get(self, "close"))
	function close.onClick(btn: any)
		RedButton.onClick(btn)
		J.SPDSettings.supportNagged(true)
		Window.hide(wnd)
	end
	close:setRect(0, link:bottom() + 2, width, 18)
	self:add(close)

	self:resize(width, Jm.toInt(f32(close:bottom())))
end

function WndSupportPrompt:hide()
	--do nothing, have to close via the close button
end

return WndSupportPrompt
