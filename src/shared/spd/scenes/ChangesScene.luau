-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/ChangesScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The changelog. The changelog classes (ui/changelist) are generated from the original by
-- tools/changelist/convert.py. On a screen too small for the right-hand panel a change opens
-- WndChanges or WndChangesTabbed. `showChangeInfo(icon, title, String...)` takes the messages as
-- arguments or one JArray.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local ChangesScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.ChangesScene", PixelScene)

ChangesScene.changesSelected = 0

function ChangesScene:init()
	PixelScene.init(self)
	self.rightPanel = nil
	self.rightScroll = nil
	self.changeTitle = nil
	self.changeBody = nil
end

-- the changelog classes in the original's switch, by changesSelected
local LISTS = {
	[0] = { "v4_X_Changes" },
	[1] = { "v3_X_Changes" },
	[2] = { "v2_X_Changes" },
	[3] = { "v1_X_Changes" },
	[4] = { "v0_9_X_Changes" },
	[5] = { "v0_8_X_Changes" },
	[6] = { "v0_7_X_Changes" },
	[7] = { "v0_6_X_Changes" },
	[8] = {
		"v0_5_X_Changes",
		"v0_4_X_Changes",
		"v0_3_X_Changes",
		"v0_2_X_Changes",
		"v0_1_X_Changes",
		"Pixel_Dungeon_Changes",
	},
}

function ChangesScene:create()
	PixelScene.create(self)

	local Assets, Camera, Messages, Icons, Chrome = J.Assets, J.Camera, J.Messages, J.Icons, J.Chrome

	J.Music.INSTANCE:playTracks(J.JArray.of(Assets.Music.THEME_1, Assets.Music.THEME_2), J.JArray.of(1, 1), false)

	local w = Camera.main.width
	local h = Camera.main.height

	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	-- background added later

	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local title = Class.make(J.IconTitle, Icons.CHANGES:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(20 - title:height()) / 2))
	)
	PixelScene.align(title)
	self:add(title)

	local btnExit = Class.make(J.ExitButton)
	btnExit:setPos(f32(f32(insets.left + w) - btnExit:width()), insets.top)
	self:add(btnExit)

	local panel = Chrome.get(Chrome.Type.TOAST)

	local pw = 135 + panel:marginLeft() + panel:marginRight() - 2
	local ph = h - 36

	if h >= PixelScene.MIN_HEIGHT_FULL and w >= 300 then
		panel:size(pw, ph)
		panel.x = f32(f32(f32(insets.left + f32(f32(w - pw) / 2)) - pw // 2) - 1)
		panel.y = f32(insets.top + 20)

		local rightPanel = Chrome.get(Chrome.Type.TOAST)
		rightPanel:size(pw, ph)
		rightPanel.x = f32(f32(f32(f32(w - pw) / 2) + pw // 2) + 1)
		rightPanel.y = 20
		self.rightPanel = rightPanel
		self:add(rightPanel)

		local rightScroll = Class.make(J.ScrollPane, Class.make(J.Component))
		self.rightScroll = rightScroll
		self:add(rightScroll)
		rightScroll:setRect(
			f32(rightPanel.x + rightPanel:marginLeft()),
			f32(f32(rightPanel.y + rightPanel:marginTop()) - 1),
			f32(rightPanel:innerWidth() + 2),
			f32(rightPanel:innerHeight() + 2)
		)
		rightScroll:scrollTo(0, 0)

		local changeTitle = Class.make(J.IconTitle, Icons.get(Icons.CHANGES), Messages.get(self, "right_title"))
		changeTitle:setPos(0, 1)
		changeTitle:setSize(pw, 20)
		self.changeTitle = changeTitle
		rightScroll:content():add(changeTitle)

		local body = Messages.get(self, "right_body")

		local changeBody = PixelScene.renderTextBlock(body, 6)
		changeBody:maxWidth(pw - panel:marginHor())
		changeBody:setPos(0, f32(changeTitle:bottom() + 2))
		self.changeBody = changeBody
		rightScroll:content():add(changeBody)
	else
		panel:size(pw, ph)
		panel.x = f32(insets.left + f32(f32(w - pw) / 2))
		panel.y = f32(insets.top + 20)
	end
	PixelScene.align(panel)
	self:add(panel)

	local changeInfos = Class.make(J.ArrayList)

	if Messages.lang() ~= J.Languages.ENGLISH then
		local langWarn = Class.make(J.ChangeInfo, "", true, Messages.get(self, "lang_warn"))
		langWarn:hardlight(J.CharSprite.WARNING)
		changeInfos:add(langWarn)
	end

	-- the history below is the original's: a notice above it says so, as lang_warn's does
	-- (src/shared/Rebrand; docs/PORTING.md section 9)
	if J.Rebrand.ON then
		changeInfos:add(Class.make(J.ChangeInfo, "", true, J.Messages.get("roguelike.changesscene.intro")))
	end

	-- case 0: default:
	local lists = LISTS[ChangesScene.changesSelected] or LISTS[0]
	for _, name in lists do
		J[name].addAllChanges(changeInfos)
	end

	local list = Class.make(J.ScrollPane, Class.make(J.Component))
	list.onClick = function(_l: any, x: number, y: number)
		for _, info in changeInfos do
			if info:onClick(x, y) then
				return
			end
		end
	end
	self:add(list)

	local content = list:content()
	content:clear()

	local posY = 0
	local nextPosY = 0
	local second = false
	for _, info in changeInfos do
		if info.major then
			posY = nextPosY
			second = false
			info:setRect(0, posY, panel:innerWidth(), 0)
			content:add(info)
			posY = info:bottom()
			nextPosY = posY
		else
			if not second then
				second = true
				info:setRect(0, posY, f32(panel:innerWidth() / 2), 0)
				content:add(info)
				nextPosY = info:bottom()
			else
				second = false
				info:setRect(f32(panel:innerWidth() / 2), posY, f32(panel:innerWidth() / 2), 0)
				content:add(info)
				nextPosY = math.max(info:bottom(), nextPosY)
				posY = nextPosY
			end
		end
	end

	content:setSize(panel:innerWidth(), Jm.toInt(math.ceil(posY)))

	list:setRect(
		f32(panel.x + panel:marginLeft()),
		f32(f32(panel.y + panel:marginTop()) - 1),
		f32(panel:innerWidth() + 2),
		f32(panel:innerHeight() + 2)
	)
	list:scrollTo(0, 0)

	local left = f32(list:left() - 4)

	if ChangesScene.changesSelected <= 3 then
		left = self:setupChangesSelectionButton(0, "v4.X", left, list:bottom(), 24)
		left = self:setupChangesSelectionButton(1, "v3.X", left, list:bottom(), 24)
		left = self:setupChangesSelectionButton(2, "v2.X", left, list:bottom(), 24)
		left = self:setupChangesSelectionButton(3, "v1.X", left, list:bottom(), 24)
		left = self:setupChangesSelectionButton(4, "PreRelease->", left, list:bottom(), 53)
	else
		left = self:setupChangesSelectionButton(3, "<-Release", left, list:bottom(), 40)
		left = self:setupChangesSelectionButton(4, "v0.9", left, list:bottom(), 22)
		left = self:setupChangesSelectionButton(5, "v0.8", left, list:bottom(), 22)
		left = self:setupChangesSelectionButton(6, "v0.7", left, list:bottom(), 22)
		left = self:setupChangesSelectionButton(7, "v0.6", left, list:bottom(), 22)
		left = self:setupChangesSelectionButton(8, "v0.5-", left, list:bottom(), 23)
	end

	self:addToBack(BG)

	self:fadeIn()
end

function ChangesScene:setupChangesSelectionButton(
	idx: number,
	text: string,
	left: number,
	top: number,
	width: number
): number
	local StyledButton = J.StyledButton
	local button = Class.make(StyledButton, J.Chrome.Type.GREY_BUTTON_TR, text, 8)
	button.onClick = function(b: any)
		StyledButton.onClick(b)
		if ChangesScene.changesSelected ~= idx then
			ChangesScene.changesSelected = idx
			J.ShatteredPixelDungeon.seamlessResetScene()
		end
	end
	if ChangesScene.changesSelected ~= idx then
		button:textColor(0xBBBBBB)
	end
	button:setRect(left, top, width, if ChangesScene.changesSelected == idx then 19 else 15)
	self:addToBack(button)
	return f32(button:right() - 2)
end

-- the messages, as arguments or one JArray
local function messagesOf(...: any): any
	local first = ...
	if J.JArray.isArray(first) then
		return first
	end
	return J.JArray.of(...)
end

function ChangesScene:updateChangesText(icon: any, title: string, ...: any)
	local messages = messagesOf(...)
	if self.changeTitle ~= nil then
		local changeTitle, changeBody, rightScroll = self.changeTitle, self.changeBody, self.rightScroll
		changeTitle:icon(icon)
		changeTitle:label(title)
		changeTitle:setPos(changeTitle:left(), changeTitle:top())

		local message = ""
		for i = 0, messages.length - 1 do
			message ..= messages[i]
			if i ~= messages.length - 1 then
				message ..= "\n\n"
			end
		end
		changeBody:text(message)
		rightScroll:content():setSize(rightScroll:width(), f32(changeBody:bottom() + 2))
		rightScroll:setSize(rightScroll:width(), rightScroll:height())
		rightScroll:scrollTo(0, 0)
	else
		if messages.length == 1 then
			self:addToFront(Class.make(J.WndChanges, icon, title, messages[0]))
		else
			self:addToFront(Class.make(J.WndChangesTabbed, icon, title, messages))
		end
	end
end

function ChangesScene.showChangeInfo(icon: any, title: string, ...: any)
	local messages = messagesOf(...)
	local s = J.ShatteredPixelDungeon.scene()
	if Class.isA(s, ChangesScene) then
		s:updateChangesText(icon, title, messages)
		return
	end
	if messages.length == 1 then
		s:addToFront(Class.make(J.WndChanges, icon, title, messages[0]))
	else
		s:addToFront(Class.make(J.WndChangesTabbed, icon, title, messages))
	end
end

function ChangesScene:onBackPressed()
	J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
end

return ChangesScene
