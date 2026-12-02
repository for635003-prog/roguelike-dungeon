-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/MenuPane.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The depth and challenge buttons are anonymous Buttons (Class.makeWith, docs/PORTING.md section
-- 3); the private static JournalButton and MenuButton are `MenuPane.JournalButton` and
-- `MenuPane.MenuButton`. The windows the buttons open (WndJournal, WndTitledMessage,
-- WndChallenges, WndStory, WndGame) are made and shown through GameScene, as the original does.
-- WndKeyBindings' and WndChallenges' texts are asked for by their full keys.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local MenuPane = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.MenuPane", Component)

MenuPane.WIDTH = 31

-- GameScene.show(new <name>(...))
local function showNew(name: string, ...: any)
	J.GameScene.show(Class.make(J[name], ...))
end

function MenuPane:createChildren()
	Component.createChildren(self)

	local Image, NinePatch, BitmapText, PixelScene = J.Image, J.NinePatch, J.BitmapText, J.PixelScene
	local Dungeon, Icons, Button, Messages = J.Dungeon, J.Icons, J.Button, J.Messages

	self.bg = Class.make(Image, J.Assets.Interfaces.MENU, 1, 0, 31, 21)
	self:add(self.bg)

	self.versionOverflowBG = Class.make(NinePatch, self.bg._texture, 1, 22, 6, 8, 3, 0, 2, 0)
	self:add(self.versionOverflowBG)

	self.version = Class.make(BitmapText, "v" .. J.Game.version, PixelScene.pixelFont)
	self.version:hardlight(0xCACFC2)
	self:add(self.version)

	self.depthIcon = Icons.get(Dungeon.level.feeling)
	self:add(self.depthIcon)

	self.depthText = Class.make(BitmapText, tostring(Dungeon.depth), PixelScene.pixelFont)
	self.depthText:hardlight(0xCACFC2)
	self.depthText:measure()
	self:add(self.depthText)

	self.depthButton = Class.makeWith(Button, {
		hoverText = function(_button: any): string?
			local Level = J.Level
			if Dungeon.level.feeling ~= Level.Feeling.NONE then
				return Dungeon.level.feeling:desc()
			else
				return nil
			end
		end,
		onClick = function(button: any)
			Button.onClick(button)
			local feeling = Dungeon.level.feeling
			if feeling == J.Level.Feeling.NONE then
				showNew("WndJournal")
			else
				showNew(
					"WndTitledMessage",
					Icons.getLarge(feeling),
					Messages.titleCase(feeling:title()),
					feeling:desc()
				)
			end
		end,
	})
	self:add(self.depthButton)

	local Challenges = J.Challenges
	if Challenges.activeChallenges() > 0 then
		self.challengeIcon = Icons.get(Icons.CHAL_COUNT)
		self:add(self.challengeIcon)

		self.challengeText = Class.make(BitmapText, tostring(Challenges.activeChallenges()), PixelScene.pixelFont)
		self.challengeText:hardlight(0xCACFC2)
		self.challengeText:measure()
		self:add(self.challengeText)

		self.challengeButton = Class.makeWith(Button, {
			onClick = function(_button: any)
				showNew("WndChallenges", Dungeon.challenges, false)
			end,
			hoverText = function(_button: any): string?
				return Messages.get(J.WndChallenges, "title")
			end,
		})
		self:add(self.challengeButton)
	end

	self.btnJournal = Class.make(MenuPane.JournalButton)
	self:add(self.btnJournal)

	self.btnMenu = Class.make(MenuPane.MenuButton)
	self:add(self.btnMenu)

	self.danger = Class.make(J.DangerIndicator)
	self:add(self.danger)

	self.pickedUp = Class.make(J.Toolbar.PickedUpItem)
	self:add(self.pickedUp)
end

function MenuPane:layout()
	Component.layout(self)

	local PixelScene, DeviceCompat = J.PixelScene, J.DeviceCompat
	local x, y = self.x, self.y
	local bg, version, versionOverflowBG = self.bg, self.version, self.versionOverflowBG

	bg.x = x
	bg.y = y

	version.scale:set(PixelScene.align(0.5))
	version:measure()
	local rightMargin = if DeviceCompat.isDesktop() then 1 else 8
	if DeviceCompat.isDebug() then
		rightMargin = 1 --don't care about hiding 'indev'
	end
	local overFlow = f32(version:width() - (bg:width() - 4 - rightMargin))
	if overFlow >= 1 then
		version.x = x + 2 - overFlow
		versionOverflowBG:size(overFlow + 3, 8)
		versionOverflowBG.x = version.x - 3
		versionOverflowBG.y = y
	else
		version.x = x + 3
		versionOverflowBG.visible = false
	end
	version.y = y + 3 - (version:baseLine() * version.scale.y) / 2
	version.y -= f32(0.001)
	PixelScene.align(version)

	local btnMenu, btnJournal = self.btnMenu, self.btnJournal
	btnMenu:setPos(x + MenuPane.WIDTH - btnMenu:width(), y)

	btnJournal:setPos(btnMenu:left() - btnJournal:width() + 2, y)

	local depthIcon, depthText = self.depthIcon, self.depthText
	depthIcon.x = btnJournal:left() - 7 + (7 - depthIcon:width()) / 2 - f32(0.1)
	depthIcon.y = y + 8
	PixelScene.align(depthIcon)

	depthText.scale:set(PixelScene.align(f32(0.67)))
	depthText.x = depthIcon.x + (depthIcon:width() - depthText:width()) / 2
	depthText.y = depthIcon.y + depthIcon:height()
	PixelScene.align(depthText)

	self.depthButton:setRect(depthIcon.x, depthIcon.y, depthIcon:width(), depthIcon:height() + depthText:height())

	local challengeIcon = self.challengeIcon
	if challengeIcon ~= nil then
		local challengeText = self.challengeText
		challengeIcon.x = btnJournal:left() - 14 + (7 - challengeIcon:width()) / 2 - f32(0.1)
		challengeIcon.y = depthIcon.y
		PixelScene.align(challengeIcon)

		challengeText.scale:set(PixelScene.align(f32(0.67)))
		challengeText.x = challengeIcon.x + (challengeIcon:width() - challengeText:width()) / 2
		challengeText.y = challengeIcon.y + challengeIcon:height()
		PixelScene.align(challengeText)

		self.challengeButton:setRect(
			challengeIcon.x,
			challengeIcon.y,
			challengeIcon:width(),
			challengeIcon:height() + challengeText:height()
		)
	end

	local danger = self.danger
	danger:setPos(x + MenuPane.WIDTH - danger:width(), y + bg._height + 1)
	danger:setSize(self._camera.width - danger:width(), danger:height())
end

function MenuPane:pickup(item: any, cell: number)
	local btnJournal = self.btnJournal
	self.pickedUp:reset(item, cell, btnJournal:centerX(), btnJournal:centerY())
end

function MenuPane:flashForPage(doc: any, page: string)
	self.btnJournal.flashingDoc = doc
	self.btnJournal.flashingPage = page
end

function MenuPane:updateKeys()
	self.btnJournal:updateKeyDisplay()
end

-- ---------------- JournalButton ----------------

local Button = J.Button
local JournalButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.MenuPane$JournalButton", Button)
MenuPane.JournalButton = JournalButton

function JournalButton:init()
	Button.init(self)
	self.flashingDoc = nil
	self.flashingPage = nil
	self.time = 0

	self._width = self.bg._width + 4
	self._height = self.bg._height + 10
end

function JournalButton:keyAction(): any
	return J.SPDAction.JOURNAL
end

function JournalButton:createChildren()
	Button.createChildren(self)

	local Image, MENU_BTN = J.Image, J.Assets.Interfaces.MENU_BTN
	self.bg = Class.make(Image, MENU_BTN, 2, 2, 13, 11)
	self:add(self.bg)

	self.journalIcon = Class.make(Image, MENU_BTN, 31, 0, 11, 6)
	self:add(self.journalIcon)

	self.keyIcon = Class.make(J.KeyDisplay)
	self:add(self.keyIcon)
	self:updateKeyDisplay()
end

function JournalButton:layout()
	Button.layout(self)

	local PixelScene = J.PixelScene
	local bg, journalIcon, keyIcon = self.bg, self.journalIcon, self.keyIcon

	bg.x = self.x + 2
	bg.y = self.y + 8

	journalIcon.x = bg.x + (bg:width() - journalIcon:width()) / 2
	journalIcon.y = bg.y + (bg:height() - journalIcon:height()) / 2
	PixelScene.align(journalIcon)

	keyIcon.x = bg.x + 1
	keyIcon.y = bg.y + 1
	keyIcon._width = bg._width - 2
	keyIcon._height = bg._height - 2
	PixelScene.align(keyIcon)
end

function JournalButton:update()
	Button.update(self)

	if self.flashingPage ~= nil then
		local StatusPane = J.StatusPane
		local journalIcon = self.journalIcon
		self.time = f32(self.time + J.Game.elapsed)
		journalIcon.am = f32(math.abs(math.cos(f32(StatusPane.FLASH_RATE * self.time))))
		self.keyIcon.am = journalIcon.am
		self.bg:brightness(f32(0.5 + journalIcon.am))
		if self.time >= math.pi / StatusPane.FLASH_RATE then
			self.time = 0
		end
	end
end

function JournalButton:updateKeyDisplay()
	local keyIcon, bg = self.keyIcon, self.bg
	keyIcon:updateKeys()
	keyIcon.visible = keyIcon:keyCount() > 0
	self.journalIcon.visible = not keyIcon.visible
	if keyIcon:keyCount() > 0 then
		bg:brightness(f32(f32(0.8) - f32(math.min(6, keyIcon:keyCount()) / 20)))
	else
		bg:resetColor()
	end
end

function JournalButton:onPointerDown()
	self.bg:brightness(1.5)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function JournalButton:onPointerUp()
	local keyIcon, bg = self.keyIcon, self.bg
	if keyIcon:keyCount() > 0 then
		bg:brightness(f32(f32(0.8) - f32(math.min(6, keyIcon:keyCount()) / 20)))
	else
		bg:resetColor()
	end
end

function JournalButton:onClick()
	self.time = 0
	self.journalIcon.am = 1
	self.keyIcon.am = 1

	local flashingDoc, flashingPage = self.flashingDoc, self.flashingPage
	if flashingPage ~= nil then
		local Document = J.Document
		local WndJournal = J.WndJournal
		if flashingDoc == Document.ALCHEMY_GUIDE then
			WndJournal.last_index = 2
			showNew("WndJournal")
		elseif flashingDoc:pageNames():contains(flashingPage) then
			if flashingDoc == Document.ADVENTURERS_GUIDE then
				WndJournal.last_index = 1
			elseif flashingDoc:isLoreDoc() then
				WndJournal.last_index = 3
				WndJournal.CatalogTab.currentItemIdx = 3
			end
			J.GameScene.show(
				Class.makeWith(
					J.WndStory,
					{
						hide = function(wnd: any)
							J.WndStory.hide(wnd)
							if J.SPDSettings.intro() then
								J.GameScene.endIntro()
							end
						end,
					},
					flashingDoc:pageSprite(flashingPage),
					flashingDoc:pageTitle(flashingPage),
					flashingDoc:pageBody(flashingPage)
				)
			)
			flashingDoc:readPage(flashingPage)
		else
			showNew("WndJournal")
		end
		self.flashingPage = nil
	else
		showNew("WndJournal")
	end
end

function JournalButton:hoverText(): string?
	local Messages = J.Messages
	return Messages.titleCase(Messages.get(J.WndKeyBindings, "journal"))
end

-- ---------------- MenuButton ----------------

local MenuButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.MenuPane$MenuButton", Button)
MenuPane.MenuButton = MenuButton

function MenuButton:init()
	Button.init(self)

	self._width = self.image._width + 4
	self._height = self.image._height + 10
end

function MenuButton:createChildren()
	Button.createChildren(self)

	self.image = Class.make(J.Image, J.Assets.Interfaces.MENU_BTN, 17, 2, 12, 11)
	self:add(self.image)
end

function MenuButton:layout()
	Button.layout(self)

	self.image.x = self.x + 2
	self.image.y = self.y + 8
end

function MenuButton:onPointerDown()
	self.image:brightness(1.5)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function MenuButton:onPointerUp()
	self.image:resetColor()
end

function MenuButton:onClick()
	showNew("WndGame")
end

function MenuButton:keyAction(): any
	return J.GameAction.BACK
end

function MenuButton:hoverText(): string?
	local Messages = J.Messages
	return Messages.titleCase(Messages.get(J.WndKeyBindings, "menu"))
end

return MenuPane
