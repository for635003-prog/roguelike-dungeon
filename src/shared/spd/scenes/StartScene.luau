-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/StartScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The save slots. The private static SaveSlotButton is StartScene.SaveSlotButton.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local StartScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.StartScene", PixelScene)

local SLOT_WIDTH = 120
local SLOT_HEIGHT = 22

local SaveSlotButton: any

function StartScene:create()
	PixelScene.create(self)

	local Camera, Icons, Messages, GamesInProgress = J.Camera, J.Icons, J.Messages, J.GamesInProgress
	local SPDSettings = J.SPDSettings

	J.Badges.loadGlobal()
	J.Journal.loadGlobal()

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height
	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local btnExit = Class.make(J.ExitButton)
	btnExit:setPos(f32(f32(insets.left + w) - btnExit:width()), insets.top)
	self:add(btnExit)

	local title = Class.make(J.IconTitle, Icons.ENTER:get(), Messages.get(self, "title"))
	title:setSize(200, 0)
	title:setPos(
		f32(insets.left + f32(f32(w - title:reqWidth()) / 2)),
		f32(insets.top + f32(f32(20 - title:height()) / 2))
	)
	PixelScene.align(title)
	self:add(title)

	local games = GamesInProgress.checkAll()

	local slotCount = math.min(GamesInProgress.MAX_SLOTS, games:size() + 1)
	local slotGap = 10 - slotCount
	local slotsHeight = slotCount * SLOT_HEIGHT + (slotCount - 1) * slotGap
	slotsHeight += 14

	while slotGap >= 2 and slotsHeight > f32(f32(h - title:bottom()) - 2) do
		slotGap -= 1
		slotsHeight -= slotCount - 1
	end

	local yPos = f32(f32(insets.top + f32(f32(f32((h - slotsHeight) + title:bottom()) + 2) / 2)) - 4)
	yPos = math.max(yPos, f32(title:bottom() + 2))
	local slotLeft = f32(insets.left + f32(f32(w - SLOT_WIDTH) / 2))

	for _, game in games do
		local existingGame = Class.make(SaveSlotButton)
		existingGame:set(game.slot)
		existingGame:setRect(slotLeft, yPos, SLOT_WIDTH, SLOT_HEIGHT)
		yPos = f32(yPos + (SLOT_HEIGHT + slotGap))
		PixelScene.align(existingGame)
		self:add(existingGame)
	end

	if games:size() < GamesInProgress.MAX_SLOTS then
		local newGame = Class.make(SaveSlotButton)
		newGame:set(GamesInProgress.firstEmpty())
		newGame:setRect(slotLeft, yPos, SLOT_WIDTH, SLOT_HEIGHT)
		yPos = f32(yPos + (SLOT_HEIGHT + slotGap))
		PixelScene.align(newGame)
		self:add(newGame)
	end

	GamesInProgress.curSlot = 0

	local sortText = ""
	local sort = SPDSettings.gamesInProgressSort()
	if sort == "level" then
		sortText = Messages.get(self, "sort_level")
	elseif sort == "last_played" then
		sortText = Messages.get(self, "sort_recent")
	end

	local StyledButton = J.StyledButton
	local btnSort = Class.make(StyledButton, J.Chrome.Type.TOAST_TR, sortText, 6)
	btnSort.onClick = function(b: any)
		StyledButton.onClick(b)

		if SPDSettings.gamesInProgressSort() == "level" then
			SPDSettings.gamesInProgressSort("last_played")
		else
			SPDSettings.gamesInProgressSort("level")
		end

		J.ShatteredPixelDungeon.seamlessResetScene()
	end
	btnSort:textColor(0xCCCCCC)

	if f32(yPos + 10) > Camera.main.height then
		btnSort:setRect(
			f32(f32(slotLeft - btnSort:reqWidth()) - 6),
			Camera.main.height - 14,
			f32(btnSort:reqWidth() + 4),
			12
		)
	else
		btnSort:setRect(slotLeft, yPos, f32(btnSort:reqWidth() + 4), 12)
	end
	if games:size() >= 2 then
		self:add(btnSort)
	end

	self:fadeIn()
end

function StartScene:onBackPressed()
	J.ShatteredPixelDungeon.switchNoFade(J.TitleScene)
end

-- ---------- SaveSlotButton ----------

SaveSlotButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.StartScene$SaveSlotButton", J.Button)
StartScene.SaveSlotButton = SaveSlotButton

function SaveSlotButton:init()
	J.Button.init(self)
	self.slot = 0
	self.newGame = false
end

function SaveSlotButton:createChildren()
	J.Button.createChildren(self)

	self.bg = J.Chrome.get(J.Chrome.Type.TOAST_TR)
	self:add(self.bg)

	self.name = J.PixelScene.renderTextBlock(9)
	self:add(self.name)

	self.lastPlayed = J.PixelScene.renderTextBlock(6)
	self:add(self.lastPlayed)
end

function SaveSlotButton:set(slot: number)
	local Messages, Icons, GamesInProgress, Window = J.Messages, J.Icons, J.GamesInProgress, J.Window
	self.slot = slot
	local info = GamesInProgress.check(slot)
	self.newGame = info == nil
	if self.newGame then
		self.name:text(Messages.get(StartScene, "new"))

		if self.hero ~= nil then
			self:remove(self.hero)
			self.hero = nil
			self:remove(self.steps)
			self.steps = nil
			self:remove(self.depth)
			self.depth = nil
			self:remove(self.classIcon)
			self.classIcon = nil
			self:remove(self.level)
			self.level = nil
		end
	else
		if info.subClass ~= J.HeroSubClass.NONE then
			self.name:text(Messages.titleCase(info.subClass:title()))
		else
			self.name:text(Messages.titleCase(info.heroClass:title()))
		end

		local Image, BitmapText = J.Image, J.BitmapText
		if self.hero == nil then
			self.hero = Class.make(Image, info.heroClass:spritesheet(), 0, 15 * info.armorTier, 12, 15)
			self:add(self.hero)

			self.steps = Class.make(Image, Icons.get(Icons.STAIRS))
			self:add(self.steps)
			self.depth = Class.make(BitmapText, J.PixelScene.pixelFont)
			self:add(self.depth)

			self.classIcon = Class.make(Image, Icons.get(info.heroClass))
			self:add(self.classIcon)
			self.level = Class.make(BitmapText, J.PixelScene.pixelFont)
			self:add(self.level)
		else
			self.hero:copy(Class.make(Image, info.heroClass:spritesheet(), 0, 15 * info.armorTier, 12, 15))

			self.classIcon:copy(Icons.get(info.heroClass))
		end

		local lastPlayed = self.lastPlayed
		local diff = J.Game.realTime - info.lastPlayed
		if diff > 99 * 30 * 24 * 60 * 60000 then
			lastPlayed:text(" ") -- show no text for >99 months ago
		elseif diff < 60000 then
			lastPlayed:text(Messages.get(StartScene, "one_minute_ago"))
		elseif diff < 2 * 60 * 60000 then
			lastPlayed:text(Messages.get(StartScene, "minutes_ago", diff // 60000))
		elseif diff < 2 * 24 * 60 * 60000 then
			lastPlayed:text(Messages.get(StartScene, "hours_ago", diff // (60 * 60000)))
		elseif diff < 2 * 30 * 24 * 60 * 60000 then
			lastPlayed:text(Messages.get(StartScene, "days_ago", diff // (24 * 60 * 60000)))
		else
			lastPlayed:text(Messages.get(StartScene, "months_ago", diff // (30 * 24 * 60 * 60000)))
		end

		self.depth:text(tostring(info.depth))
		self.depth:measure()

		self.level:text(tostring(info.level))
		self.level:measure()

		if info.challenges > 0 then
			self.name:hardlight(Window.TITLE_COLOR)
			lastPlayed:hardlight(Window.TITLE_COLOR)
			self.depth:hardlight(Window.TITLE_COLOR)
			self.level:hardlight(Window.TITLE_COLOR)
		else
			self.name:resetColor()
			lastPlayed:resetColor()
			self.depth:resetColor()
			self.level:resetColor()
		end

		if info.daily then
			if info.dailyReplay then
				self.steps:hardlight(1, 0.5, 2)
			else
				self.steps:hardlight(0.5, 1, 2)
			end
		elseif info.customSeed ~= "" then
			self.steps:hardlight(1, 1.5, 0.67)
		end
	end

	self:layout()
end

function SaveSlotButton:layout()
	J.Button.layout(self)

	local x, y, width, height = self.x, self.y, self._width, self._height
	local bg, name, lastPlayed = self.bg, self.name, self.lastPlayed

	bg.x = x
	bg.y = y
	bg:size(width, height)

	local hero = self.hero
	if hero ~= nil then
		hero.x = f32(x + 8)
		hero.y = f32(y + f32(f32(height - f32(hero:height())) / 2))
		PixelScene.align(hero)

		name:setPos(
			f32(f32(hero.x + f32(hero:width())) + 6),
			f32(y + f32(f32(f32(f32(height - name:height()) - lastPlayed:height()) - 2) / 2))
		)
		PixelScene.align(name)

		lastPlayed:setPos(f32(f32(hero.x + f32(hero:width())) + 6), f32(name:bottom() + 2))

		local classIcon, level, steps, depth = self.classIcon, self.level, self.steps, self.depth
		classIcon.x = f32(f32(f32(x + width) - 24) + f32(f32(16 - f32(classIcon:width())) / 2))
		classIcon.y = f32(y + f32(f32(height - f32(classIcon:height())) / 2))
		PixelScene.align(classIcon)

		level.x = f32(classIcon.x + f32(f32(f32(classIcon:width()) - f32(level:width())) / 2))
		level.y = f32(f32(classIcon.y + f32(f32(f32(classIcon:height()) - f32(level:height())) / 2)) + 1)
		PixelScene.align(level)

		steps.x = f32(f32(f32(x + width) - 40) + f32(f32(16 - f32(steps:width())) / 2))
		steps.y = f32(y + f32(f32(height - f32(steps:height())) / 2))
		PixelScene.align(steps)

		depth.x = f32(steps.x + f32(f32(f32(steps:width()) - f32(depth:width())) / 2))
		depth.y = f32(f32(steps.y + f32(f32(f32(steps:height()) - f32(depth:height())) / 2)) + 1)
		PixelScene.align(depth)
	else
		name:setPos(f32(x + f32(f32(width - name:width()) / 2)), f32(y + f32(f32(height - name:height()) / 2)))
		PixelScene.align(name)
	end
end

function SaveSlotButton:onPointerDown()
	self.bg:brightness(1.2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
end

function SaveSlotButton:onPointerUp()
	self.bg:resetColor()
end

function SaveSlotButton:onClick()
	local GamesInProgress, SPD = J.GamesInProgress, J.ShatteredPixelDungeon
	if self.newGame then
		GamesInProgress.selectedClass = nil
		GamesInProgress.curSlot = self.slot
		SPD.switchScene(J.HeroSelectScene)
	else
		SPD.scene():add(Class.make(J.WndGameInProgress, self.slot))
	end
end

return StartScene
