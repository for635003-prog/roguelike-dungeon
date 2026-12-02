-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/WelcomeScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The first screen: the intro text for a new player, or what changed for one who updated.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local WelcomeScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.WelcomeScene", PixelScene)

local function LATEST_UPDATE(): number
	return J.ShatteredPixelDungeon.v4_0_0
end

-- used so that the game does not keep showing the window forever if cleaning fails
local triedCleaningTemp = false

function WelcomeScene:create()
	PixelScene.create(self)

	local SPDSettings, SPD, Messages, Icons = J.SPDSettings, J.ShatteredPixelDungeon, J.Messages, J.Icons
	local Camera, StyledButton = J.Camera, J.StyledButton

	local previousVersion = SPDSettings.version()

	if not triedCleaningTemp and J.FileUtils.cleanTempFiles() then
		local wnd = Class.make(
			J.WndHardNotification,
			Icons.get(Icons.WARNING),
			Messages.get(J.WndError, "title"),
			Messages.get(self, "save_warning"),
			Messages.get(self, "continue"),
			5
		)
		local superHide = wnd.hide
		wnd.hide = function(w: any)
			superHide(w)
			triedCleaningTemp = true
			SPD.resetScene()
		end
		self:add(wnd)
		return
	end

	if J.Game.versionCode == previousVersion and not SPDSettings.intro() then
		SPD.switchNoFade(J.TitleScene)
		return
	end

	local Assets = J.Assets
	J.Music.INSTANCE:playTracks(J.JArray.of(Assets.Music.THEME_1, Assets.Music.THEME_2), J.JArray.of(1, 1), false)

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height
	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	-- darkens the arches
	self:add(Class.make(J.ColorBlock, w, h, 0x44000000))

	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local BannerSprites = J.BannerSprites
	local title = BannerSprites.get(
		if PixelScene.landscape() then BannerSprites.Type.TITLE_LAND else BannerSprites.Type.TITLE_PORT
	)
	self:add(title)

	local topRegion = math.max(f32(title._height - 6), f32(h * f32(0.45)))

	title.x = f32(insets.left + f32(f32(w - f32(title:width())) / 2))
	title.y = f32(f32(insets.top + 2) + f32(f32(topRegion - f32(title:height())) / 2))

	PixelScene.align(title)

	if PixelScene.landscape() then
		self:placeTorch(f32(title.x + 30), f32(title.y + 35))
		self:placeTorch(f32(f32(title.x + title._width) - 30), f32(title.y + 35))
	else
		self:placeTorch(f32(title.x + 16), f32(title.y + 70))
		self:placeTorch(f32(f32(title.x + title._width) - 16), f32(title.y + 70))
	end

	local signs = Class.make(
		J.Image,
		BannerSprites.get(
			if PixelScene.landscape() then BannerSprites.Type.TITLE_GLOW_LAND else BannerSprites.Type.TITLE_GLOW_PORT
		)
	)
	signs.time = 0
	signs.update = function(s: any)
		J.Image.update(s)
		s.time = f32(s.time + J.Game.elapsed)
		s.am = math.max(0, f32(math.sin(s.time)))
		if s.time >= f32(1.5 * math.pi) then
			s.time = 0
		end
	end
	signs.draw = function(s: any)
		J.Blending.setLightMode()
		J.Image.draw(s)
		J.Blending.setNormalMode()
	end
	signs.x = f32(title.x + f32(f32(f32(title:width()) - f32(signs:width())) / 2))
	signs.y = title.y
	self:add(signs)

	local okay = Class.make(StyledButton, J.Chrome.Type.GREY_BUTTON_TR, Messages.get(self, "continue"))
	okay.onClick = function(b: any)
		StyledButton.onClick(b)
		local GamesInProgress = J.GamesInProgress
		if previousVersion == 0 or SPDSettings.intro() then
			if previousVersion > 0 then
				self:updateVersion(previousVersion)
			end

			SPDSettings.version(J.Game.versionCode)
			GamesInProgress.selectedClass = nil
			GamesInProgress.curSlot = GamesInProgress.firstEmpty()
			if GamesInProgress.curSlot == -1 or J.Rankings.INSTANCE.totalNumber > 0 then
				SPDSettings.intro(false)
				SPD.switchScene(J.TitleScene)
			else
				SPD.switchScene(J.HeroSelectScene)
			end
		else
			self:updateVersion(previousVersion)
			SPD.switchScene(J.TitleScene)
		end
	end

	local buttonY = f32(insets.top + math.min(f32(topRegion + (if PixelScene.landscape() then 60 else 120)), h - 24))

	local buttonAreaWidth = if PixelScene.landscape() then PixelScene.MIN_WIDTH_L - 6 else PixelScene.MIN_WIDTH_P - 2
	local btnAreaLeft = f32(insets.left + f32(f32(w - buttonAreaWidth) / 2))
	if previousVersion ~= 0 and not SPDSettings.intro() then
		local changes = Class.make(StyledButton, J.Chrome.Type.GREY_BUTTON_TR, Messages.get(J.TitleScene, "changes"))
		changes.onClick = function(b: any)
			StyledButton.onClick(b)
			self:updateVersion(previousVersion)
			SPD.switchScene(J.ChangesScene)
		end
		okay:setRect(btnAreaLeft, buttonY, f32(f32(buttonAreaWidth / 2) - 1), 20)
		self:add(okay)

		changes:setRect(f32(okay:right() + 1), buttonY, okay:width(), 20)
		changes:icon(Icons.get(Icons.CHANGES))
		self:add(changes)
	else
		okay:text(Messages.get(J.TitleScene, "enter"))
		okay:setRect(btnAreaLeft, buttonY, buttonAreaWidth, 20)
		okay:icon(Icons.get(Icons.ENTER))
		self:add(okay)
	end

	local text = PixelScene.renderTextBlock(6)
	local message
	if previousVersion == 0 or SPDSettings.intro() then
		message = J.Document.INTROS:pageBody(0)
	elseif previousVersion <= J.Game.versionCode then
		if previousVersion < LATEST_UPDATE() then
			message = Messages.get(self, "update_intro")
			message ..= "\n\n" .. Messages.get(self, "update_msg")
		else
			-- TODO: change the messages here in accordance with the type of patch.
			message = Messages.get(self, "patch_intro")
			message ..= "\n"
			message ..= "\n" .. Messages.get(self, "patch_balance")
			message ..= "\n" .. Messages.get(self, "patch_bugfixes")
			message ..= "\n" .. Messages.get(self, "patch_translations")
		end
	else
		message = Messages.get(self, "what_msg")
	end

	text:text(message, math.min(w - 20, 300))
	local titleBottom = f32(title.y + f32(title:height()))
	local textSpace = f32(f32(okay:top() - titleBottom) - 4)
	text:setPos(
		f32(insets.left + f32(f32(w - text:width()) / 2)),
		f32(f32(titleBottom + 2) + f32(f32(textSpace - text:height()) / 2))
	)
	self:add(text)

	if SPDSettings.intro() and J.ControllerHandler.isControllerConnected() then
		local wnd = Class.make(
			J.WndHardNotification,
			Icons.CONTROLLER:get(),
			Messages.get(WelcomeScene, "controller_title"),
			Messages.get(WelcomeScene, "controller_body"),
			Messages.get(WelcomeScene, "controller_okay"),
			0
		)
		wnd.onBackPressed = function(_w: any)
			-- do nothing, must press the okay button
		end
		self:addToFront(wnd)
	end

	if SPDSettings.language() == J.Languages.ARABIC then
		self:addToFront(Class.make(J.WndSettings.WndArabicWarn))
	end
end

function WelcomeScene:placeTorch(x: number, y: number)
	local fb = Class.make(J.Fireball)
	fb.x = f32(x - f32(f32(fb:width()) / 2))
	fb.y = f32(y - f32(fb:height()))

	PixelScene.align(fb)
	self:add(fb)
end

function WelcomeScene:updateVersion(previousVersion: number)
	-- update rankings, to update any data which may be outdated
	if previousVersion < LATEST_UPDATE() then
		J.Badges.loadGlobal()
		J.Journal.loadGlobal()

		local Rankings, FileUtils, Game = J.Rankings, J.FileUtils, J.Game
		local INSTANCE = Rankings.INSTANCE
		local ok, err = pcall(function()
			INSTANCE:load()
			for _, rec in INSTANCE.records:toArray() do
				local okRec, errRec = pcall(function()
					INSTANCE:loadGameData(rec)
					INSTANCE:saveGameData(rec)
				end)
				if not okRec then
					-- if we encounter a fatal per-record error, then clear that record's data
					rec.gameData = nil
					Game.reportException("RuntimeException: Rankings Updating Failed! " .. tostring(errRec))
				end
			end
			if INSTANCE.latestDaily ~= nil then
				local okDaily, errDaily = pcall(function()
					INSTANCE:loadGameData(INSTANCE.latestDaily)
					INSTANCE:saveGameData(INSTANCE.latestDaily)
				end)
				if not okDaily then
					-- if we encounter a fatal per-record error, then clear that record's data
					INSTANCE.latestDaily.gameData = nil
					Game.reportException("RuntimeException: Rankings Updating Failed! " .. tostring(errDaily))
				end
			end
			J.Collections.sort(INSTANCE.records, Rankings.scoreComparator)
			INSTANCE:save()
		end)
		if not ok then
			-- if we encounter a fatal error, then just clear the rankings
			FileUtils.deleteFile(Rankings.RANKINGS_FILE)
			Game.reportException("RuntimeException: Rankings Updating Failed! " .. tostring(err))
		end
		J.Dungeon.daily = false
		J.Dungeon.dailyReplay = false

		J.Badges.saveGlobal(true)
		J.Journal.saveGlobal(true)
	end

	J.SPDSettings.version(J.Game.versionCode)
end

return WelcomeScene
