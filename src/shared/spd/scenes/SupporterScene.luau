-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/SupporterScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The page about supporting the original's author. The private static SupporterMessage is
-- SupporterScene.SupporterMessage; the link asks the platform to open the original's address.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local SupporterScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.SupporterScene", PixelScene)

local BTN_HEIGHT = 22
local GAP = 2

local SupporterMessage: any

function SupporterScene:create()
	PixelScene.create(self)

	local Camera, Icons, Messages = J.Camera, J.Icons, J.Messages

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height
	local insets = self:getCommonInsets()

	local elementWidth = if PixelScene.landscape() then 202 else 120

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	w = Jm.toInt(f32(w - f32(insets.right + insets.left)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local btnExit = Class.make(J.ExitButton)
	btnExit:setPos(f32(f32(insets.left + w) - btnExit:width()), insets.top)
	self:add(btnExit)

	local title = Class.make(J.IconTitle, Icons.GOLD:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(20 - title:height()) / 2))
	)
	PixelScene.align(title)
	self:add(title)

	local msg = Class.make(SupporterMessage)
	msg:setSize(elementWidth, 0)
	self:add(msg)

	local link = Class.make(J.StyledButton, J.Chrome.Type.GREY_BUTTON_TR, Messages.get(self, "supporter_link"))
	link.onClick = function(b: any)
		J.StyledButton.onClick(b)
		local address = "https://www.patreon.com/ShatteredPixel"
		-- tracking codes, so that the website knows where this pageview came from
		address ..= "?utm_source=shatteredpd"
		address ..= "&utm_medium=supporter_page"
		address ..= "&utm_campaign=ingame_link"
		J.Game.platform:openURI(address)
	end
	link:icon(Icons.get(Icons.GOLD))
	link:textColor(J.Window.TITLE_COLOR)
	link:setSize(elementWidth, BTN_HEIGHT)
	self:add(link)

	local elementHeight = f32(msg:height() + BTN_HEIGHT + GAP)

	local top = f32(f32(insets.top + 16) + f32(f32(h - 16 - elementHeight) / 2))
	local left = f32(insets.left + f32(f32(w - elementWidth) / 2))

	msg:setPos(left, top)
	PixelScene.align(msg)

	link:setPos(left, f32(msg:bottom() + GAP))
	PixelScene.align(link)
end

function SupporterScene:onBackPressed()
	J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
end

-- ---------- SupporterMessage ----------

SupporterMessage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.SupporterScene$SupporterMessage", J.Component)
SupporterScene.SupporterMessage = SupporterMessage

function SupporterMessage:createChildren()
	local Messages = J.Messages
	self.bg = J.Chrome.get(J.Chrome.Type.GREY_BUTTON_TR)
	self:add(self.bg)

	local message = Messages.get(SupporterScene, "intro")
	message ..= "\n\n" .. Messages.get(SupporterScene, "patreon_msg")
	if Messages.lang() ~= J.Languages.ENGLISH then
		message ..= "\n" .. Messages.get(SupporterScene, "patreon_english")
	end
	message ..= "\n\n- Evan"

	self.text = J.PixelScene.renderTextBlock(message, 6)
	self:add(self.text)

	self.icon = J.Icons.get(J.Icons.SHPX)
	self:add(self.icon)
end

function SupporterMessage:layout()
	local bg, text, icon = self.bg, self.text, self.icon
	local x, y = self.x, self.y
	bg.x = x
	bg.y = y

	text:maxWidth(Jm.toInt(self._width) - bg:marginHor())
	text:setPos(f32(x + bg:marginLeft()), f32(f32(y + bg:marginTop()) + 1))

	icon.y = f32(f32(text:bottom() - f32(icon:height())) + 4)
	icon.x = f32(x + 25)

	self._height = f32(f32(text:bottom() + 3) - y)

	self._height = f32(self._height + bg:marginBottom())

	bg:size(self._width, self._height)
end

return SupporterScene
