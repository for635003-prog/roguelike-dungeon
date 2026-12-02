-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/TitleScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The title screen. The anonymous buttons are StyledButtons with their overrides on the instance
-- (docs/PORTING.md section 3); the private static nested buttons are TitleScene.NewsButton,
-- ChangesButton, SettingsButton and SupportButton. A java.util.Date is its time in milliseconds
-- (services/news/NewsArticle). Under Rebrand.ON the supporter and news buttons are not added and
-- the rest close up (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local TitleScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.TitleScene", PixelScene)

local NewsButton: any, ChangesButton: any, SettingsButton: any, SupportButton: any

function TitleScene:init()
	PixelScene.init(self)
	self.title = nil
	self.leftFB = nil
	self.rightFB = nil
	self.signs = nil

	self.btnPlay = nil
	self.btnSupport = nil
	self.btnRankings = nil
	self.btnJournal = nil
	self.btnNews = nil
	self.btnChanges = nil
	self.btnSettings = nil
	self.btnAbout = nil

	self.version = nil
	self.btnFade = nil
	self.btnExit = nil

	self.uiAlpha = 0
end

function TitleScene:create()
	PixelScene.create(self)

	local Assets, Camera, Messages, Icons = J.Assets, J.Camera, J.Messages, J.Icons
	local SPD, GamesInProgress = J.ShatteredPixelDungeon, J.GamesInProgress
	local StyledButton, DeviceCompat = J.StyledButton, J.DeviceCompat
	local JArray = J.JArray

	J.Music.INSTANCE:playTracks(JArray.of(Assets.Music.THEME_1, Assets.Music.THEME_2), JArray.of(1, 1), false)

	PixelScene.uiCamera.visible = false

	local w = Camera.main.width
	local h = Camera.main.height

	local insets = self:getCommonInsets()

	local BG = Class.make(J.TitleBackground, w, h)
	self:add(BG)

	-- int -= float: the sum is a float and the result is cast back to int
	w = Jm.toInt(f32(w - f32(insets.left + insets.right)))
	h = Jm.toInt(f32(h - f32(insets.top + insets.bottom)))

	local BannerSprites = J.BannerSprites
	local title = BannerSprites.get(
		if PixelScene.landscape() then BannerSprites.Type.TITLE_LAND else BannerSprites.Type.TITLE_PORT
	)
	self.title = title
	self:add(title)

	local topRegion = math.max(f32(title._height - 6), f32(h * f32(0.45)))

	title.x = f32(insets.left + f32(f32(w - f32(title:width())) / 2))
	title.y = f32(f32(insets.top + 2) + f32(f32(topRegion - f32(title:height())) / 2))

	PixelScene.align(title)

	if PixelScene.landscape() then
		self.leftFB = self:placeTorch(f32(title.x + 30), f32(title.y + 35))
		self.rightFB = self:placeTorch(f32(f32(title.x + title._width) - 30), f32(title.y + 35))
	else
		self.leftFB = self:placeTorch(f32(title.x + 16), f32(title.y + 70))
		self.rightFB = self:placeTorch(f32(f32(title.x + title._width) - 16), f32(title.y + 70))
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
		s.am = math.min(s.am, title.am)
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
	self.signs = signs
	self:add(signs)

	local GREY_TR = J.Chrome.Type.GREY_BUTTON_TR

	local btnPlay = Class.make(StyledButton, GREY_TR, Messages.get(self, "enter"))
	btnPlay.onClick = function(_b: any)
		if GamesInProgress.checkAll():size() == 0 then
			GamesInProgress.selectedClass = nil
			GamesInProgress.curSlot = 1
			SPD.switchScene(J.HeroSelectScene)
		else
			SPD.switchNoFade(J.StartScene)
		end
	end
	btnPlay.onLongClick = function(b: any): boolean
		-- making it easier to start runs quickly while debugging
		if DeviceCompat.isDebug() then
			GamesInProgress.selectedClass = nil
			GamesInProgress.curSlot = 1
			SPD.switchScene(J.HeroSelectScene)
			return true
		end
		return StyledButton.onLongClick(b)
	end
	btnPlay:icon(Icons.get(Icons.ENTER))
	self.btnPlay = btnPlay
	self:add(btnPlay)

	local btnSupport = Class.make(SupportButton, GREY_TR, Messages.get(self, "support"))
	self.btnSupport = btnSupport
	-- this game links to no supporter page: the button is made but not added, as the original's
	-- docs/recommended-changes.md says (src/shared/Rebrand)
	if not J.Rebrand.ON then
		self:add(btnSupport)
	end

	local btnRankings = Class.make(StyledButton, GREY_TR, Messages.get(self, "rankings"))
	btnRankings.onClick = function(_b: any)
		SPD.switchNoFade(J.RankingsScene)
	end
	btnRankings:icon(Icons.get(Icons.RANKINGS))
	self.btnRankings = btnRankings
	self:add(btnRankings)
	J.Dungeon.daily = false
	J.Dungeon.dailyReplay = false

	local btnJournal = Class.make(StyledButton, GREY_TR, Messages.get(self, "journal"))
	btnJournal.onClick = function(_b: any)
		SPD.switchNoFade(J.JournalScene)
	end
	btnJournal:icon(Icons.get(Icons.JOURNAL))
	self.btnJournal = btnJournal
	self:add(btnJournal)

	local btnNews = Class.make(NewsButton, GREY_TR, Messages.get(self, "news"))
	btnNews:icon(Icons.get(Icons.NEWS))
	self.btnNews = btnNews
	-- the original's news feed is its blog: the button is made but not added, as the original's
	-- docs/recommended-changes.md says (src/shared/Rebrand)
	if not J.Rebrand.ON then
		self:add(btnNews)
	end

	local btnChanges = Class.make(ChangesButton, GREY_TR, Messages.get(self, "changes"))
	btnChanges:icon(Icons.get(Icons.CHANGES))
	self.btnChanges = btnChanges
	self:add(btnChanges)

	local btnSettings = Class.make(SettingsButton, GREY_TR, Messages.get(self, "settings"))
	self.btnSettings = btnSettings
	self:add(btnSettings)

	local btnAbout = Class.make(StyledButton, GREY_TR, Messages.get(self, "about"))
	btnAbout.onClick = function(_b: any)
		SPD.switchScene(J.AboutScene)
	end
	btnAbout:icon(Icons.get(Icons.SHPX))
	self.btnAbout = btnAbout
	self:add(btnAbout)

	local BTN_HEIGHT = 20
	local GAP = Jm.idiv(Jm.toInt(f32(f32(h - topRegion) - (if PixelScene.landscape() then 3 else 4) * BTN_HEIGHT)), 3)
	GAP = Jm.idiv(GAP, if PixelScene.landscape() then 3 else 5)
	GAP = math.max(GAP, 2)

	local buttonAreaWidth = if PixelScene.landscape() then PixelScene.MIN_WIDTH_L - 6 else PixelScene.MIN_WIDTH_P - 2
	local btnAreaLeft = f32(insets.left + f32(f32(w - buttonAreaWidth) / 2))
	if J.Rebrand.ON then
		-- no supporter or news button (src/shared/Rebrand): the original's rows close up. Play takes
		-- its row alone; in landscape Rankings and Journal share theirs in halves, in portrait Changes
		-- takes the row it shared with News. Every other size, gap and step is the original's.
		btnPlay:setRect(btnAreaLeft, f32(f32(insets.top + topRegion) + GAP), buttonAreaWidth, BTN_HEIGHT)
		PixelScene.align(btnPlay)
		local half = f32(f32(buttonAreaWidth / 2) - 1)
		btnRankings:setRect(btnPlay:left(), f32(btnPlay:bottom() + GAP), half, BTN_HEIGHT)
		btnJournal:setRect(f32(btnRankings:right() + 2), btnRankings:top(), half, BTN_HEIGHT)
		if PixelScene.landscape() then
			local third = f32(math.floor(f32(buttonAreaWidth / 3)) - 1)
			btnSettings:setRect(btnRankings:left(), f32(btnRankings:bottom() + GAP), third, BTN_HEIGHT)
			btnChanges:setRect(f32(btnSettings:right() + 2), btnSettings:top(), third, BTN_HEIGHT)
			btnAbout:setRect(f32(btnChanges:right() + 2), btnSettings:top(), third, BTN_HEIGHT)
		else
			btnChanges:setRect(btnRankings:left(), f32(btnRankings:bottom() + GAP), btnPlay:width(), BTN_HEIGHT)
			btnSettings:setRect(btnChanges:left(), f32(btnChanges:bottom() + GAP), half, BTN_HEIGHT)
			btnAbout:setRect(f32(btnSettings:right() + 2), btnSettings:top(), half, BTN_HEIGHT)
		end
	elseif PixelScene.landscape() then
		btnPlay:setRect(
			btnAreaLeft,
			f32(f32(insets.top + topRegion) + GAP),
			f32(f32(buttonAreaWidth / 2) - 1),
			BTN_HEIGHT
		)
		PixelScene.align(btnPlay)
		btnSupport:setRect(f32(btnPlay:right() + 2), btnPlay:top(), btnPlay:width(), BTN_HEIGHT)
		btnRankings:setRect(
			btnPlay:left(),
			f32(btnPlay:bottom() + GAP),
			f32(math.floor(f32(buttonAreaWidth / 3)) - 1),
			BTN_HEIGHT
		)
		btnJournal:setRect(f32(btnRankings:right() + 2), btnRankings:top(), btnRankings:width(), BTN_HEIGHT)
		btnNews:setRect(f32(btnJournal:right() + 2), btnJournal:top(), btnRankings:width(), BTN_HEIGHT)
		btnSettings:setRect(btnRankings:left(), f32(btnRankings:bottom() + GAP), btnRankings:width(), BTN_HEIGHT)
		btnChanges:setRect(f32(btnSettings:right() + 2), btnSettings:top(), btnRankings:width(), BTN_HEIGHT)
		btnAbout:setRect(f32(btnChanges:right() + 2), btnSettings:top(), btnRankings:width(), BTN_HEIGHT)
	else
		btnPlay:setRect(btnAreaLeft, f32(f32(insets.top + topRegion) + GAP), buttonAreaWidth, BTN_HEIGHT)
		PixelScene.align(btnPlay)
		btnSupport:setRect(btnPlay:left(), f32(btnPlay:bottom() + GAP), btnPlay:width(), BTN_HEIGHT)
		btnRankings:setRect(
			btnPlay:left(),
			f32(btnSupport:bottom() + GAP),
			f32(f32(btnPlay:width() / 2) - 1),
			BTN_HEIGHT
		)
		btnJournal:setRect(f32(btnRankings:right() + 2), btnRankings:top(), btnRankings:width(), BTN_HEIGHT)
		btnNews:setRect(btnRankings:left(), f32(btnRankings:bottom() + GAP), btnRankings:width(), BTN_HEIGHT)
		btnChanges:setRect(f32(btnNews:right() + 2), btnNews:top(), btnNews:width(), BTN_HEIGHT)
		btnSettings:setRect(btnNews:left(), f32(btnNews:bottom() + GAP), btnRankings:width(), BTN_HEIGHT)
		btnAbout:setRect(f32(btnSettings:right() + 2), btnSettings:top(), btnSettings:width(), BTN_HEIGHT)
	end

	local version = Class.make(J.BitmapText, "v" .. J.Game.version, PixelScene.pixelFont)
	version:measure()
	version:hardlight(0x888888)
	version.x = f32(f32(f32(insets.left + w) - f32(version:width())) - (if DeviceCompat.isDesktop() then 4 else 8))
	version.y = f32(f32(f32(insets.top + h) - f32(version:height())) - (if DeviceCompat.isDesktop() then 2 else 4))
	self.version = version
	self:add(version)

	local btnFade = Class.make(J.IconButton, Icons.CHEVRON:get())
	btnFade.onClick = function(b: any)
		b:enable(false)
		local tweener = Class.make(J.Tweener, b.parent, 0.5)
		tweener.updateValues = function(_t: any, progress: number)
			if not self.btnFade.active then
				self.uiAlpha = f32(1 - progress)
				self:updateFade()
			end
		end
		b.parent:add(tweener)
	end
	btnFade:icon():originToCenter()
	btnFade:icon().angle = 180
	btnFade:setRect(
		f32(btnAreaLeft + f32(f32(buttonAreaWidth - 16) / 2)),
		f32(f32(Camera.main.height - 16) - insets.bottom),
		16,
		16
	)
	self.btnFade = btnFade
	self:add(btnFade)

	local PointerEvent = J.PointerEvent
	local fadeResetter = Class.make(J.PointerArea, 0, 0, Camera.main.width, Camera.main.height)
	fadeResetter.onSignal = function(a: any, event: any): boolean
		if event ~= nil and event.type == PointerEvent.Type.UP and not self.btnPlay.active then
			local tweener = Class.make(J.Tweener, a.parent, 0.5)
			tweener.updateValues = function(_t: any, progress: number)
				self.uiAlpha = progress
				self:updateFade()
				if progress >= 1 then
					self.btnFade:enable(true)
				end
			end
			a.parent:add(tweener)
		end
		return false
	end
	self:add(fadeResetter)

	if DeviceCompat.isDesktop() then
		local btnExit = Class.make(J.ExitButton)
		btnExit:setPos(w - btnExit:width(), 0)
		self.btnExit = btnExit
		self:add(btnExit)
	end

	local Badges, SPDSettings = J.Badges, J.SPDSettings
	Badges.loadGlobal()
	if Badges.isUnlocked(Badges.Badge.VICTORY) and not SPDSettings.victoryNagged() then
		SPDSettings.victoryNagged(true)
		self:add(Class.make(J.WndVictoryCongrats))
	end

	self:fadeIn()
end

function TitleScene:updateFade()
	local alpha = J.GameMath.gate(0, self.uiAlpha, 1)

	self.title.am = alpha
	self.leftFB.am = alpha
	self.rightFB.am = alpha
	-- signs.am = alpha; handles this itself

	local buttons = {
		self.btnPlay,
		self.btnSupport,
		self.btnRankings,
		self.btnJournal,
		self.btnNews,
		self.btnChanges,
		self.btnSettings,
		self.btnAbout,
	}
	for _, b in buttons do
		b:enable(alpha ~= 0)
	end
	for _, b in buttons do
		b:alpha(alpha)
	end

	self.version:alpha(alpha)
	self.btnFade:icon():alpha(alpha)
	if self.btnExit ~= nil then
		self.btnExit:enable(alpha ~= 0)
		self.btnExit:icon():alpha(alpha)
	end
end

function TitleScene:placeTorch(x: number, y: number): any
	local fb = Class.make(J.Fireball)
	fb.x = f32(x - f32(f32(fb:width()) / 2))
	fb.y = f32(y - f32(fb:height()))

	PixelScene.align(fb)
	self:add(fb)
	return fb
end

-- ---------- NewsButton ----------

NewsButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.TitleScene$NewsButton", J.StyledButton)
TitleScene.NewsButton = NewsButton

function NewsButton:init(type: any, label: string)
	J.StyledButton.init(self, type, label)
	if J.SPDSettings.news() then
		J.News.checkForNews()
	end
	self.unreadCount = -1
end

function NewsButton:update()
	J.StyledButton.update(self)

	local News, SPDSettings = J.News, J.SPDSettings
	if self.unreadCount == -1 and News.articlesAvailable() then
		local lastRead = SPDSettings.newsLastRead()
		if lastRead == 0 then
			if News.articles():get(0) ~= nil then
				SPDSettings.newsLastRead(News.articles():get(0).date)
			end
		else
			self.unreadCount = News.unreadArticles(SPDSettings.newsLastRead())
			if self.unreadCount > 0 then
				self.unreadCount = math.min(self.unreadCount, 9)
				self:text(self:text() .. "(" .. self.unreadCount .. ")")
			end
		end
	end

	if self.unreadCount > 0 then
		self:textColor(
			J.ColorMath.interpolate(
				0xFFFFFF,
				J.Window.SHPX_COLOR,
				f32(0.5 + f32(f32(math.sin(J.Game.timeTotal * 5)) / 2))
			)
		)
	end
end

function NewsButton:onClick()
	J.StyledButton.onClick(self)
	J.ShatteredPixelDungeon.switchNoFade(J.NewsScene)
end

-- ---------- ChangesButton ----------

ChangesButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.TitleScene$ChangesButton", J.StyledButton)
TitleScene.ChangesButton = ChangesButton

function ChangesButton:init(type: any, label: string)
	J.StyledButton.init(self, type, label)
	if J.SPDSettings.updates() then
		J.Updates.checkForUpdate()
	end
	self.updateShown = false
end

function ChangesButton:update()
	J.StyledButton.update(self)

	if not self.updateShown and J.Updates.updateAvailable() then
		self.updateShown = true
		self:text(J.Messages.get(TitleScene, "update"))
	end

	if self.updateShown then
		self:textColor(
			J.ColorMath.interpolate(
				0xFFFFFF,
				J.Window.SHPX_COLOR,
				f32(0.5 + f32(f32(math.sin(J.Game.timeTotal * 5)) / 2))
			)
		)
	end
end

function ChangesButton:onClick()
	local Updates, Messages, SPD = J.Updates, J.Messages, J.ShatteredPixelDungeon
	if Updates.updateAvailable() then
		local update = Updates.updateData()

		local wnd = Class.make(
			J.WndOptions,
			J.Icons.get(J.Icons.CHANGES),
			if update.versionName == nil
				then Messages.get(self, "title")
				else Messages.get(self, "versioned_title", update.versionName),
			if update.desc == nil then Messages.get(self, "desc") else update.desc,
			Messages.get(self, "update"),
			Messages.get(self, "changes")
		)
		wnd.onSelect = function(_w: any, index: number)
			if index == 0 then
				Updates.launchUpdate(Updates.updateData())
			elseif index == 1 then
				J.ChangesScene.changesSelected = 0
				SPD.switchNoFade(J.ChangesScene)
			end
		end
		SPD.scene():addToFront(wnd)
	else
		J.ChangesScene.changesSelected = 0
		SPD.switchNoFade(J.ChangesScene)
	end
end

-- ---------- SettingsButton ----------

SettingsButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.TitleScene$SettingsButton", J.StyledButton)
TitleScene.SettingsButton = SettingsButton

function SettingsButton:init(type: any, label: string)
	J.StyledButton.init(self, type, label)
	local Messages, Icons = J.Messages, J.Icons
	if Messages.lang():status() == J.Languages.Status.X_UNFINISH then
		self:icon(Icons.get(Icons.LANGS))
		self._icon:hardlight(1.5, 0, 0)
	else
		self:icon(Icons.get(Icons.PREFS))
	end
end

function SettingsButton:update()
	J.StyledButton.update(self)

	if J.Messages.lang():status() == J.Languages.Status.X_UNFINISH then
		self:textColor(
			J.ColorMath.interpolate(
				0xFFFFFF,
				J.CharSprite.NEGATIVE,
				f32(0.5 + f32(f32(math.sin(J.Game.timeTotal * 5)) / 2))
			)
		)
	end
end

function SettingsButton:onClick()
	if J.Messages.lang():status() == J.Languages.Status.X_UNFINISH then
		J.WndSettings.last_index = 5
	end
	J.ShatteredPixelDungeon.scene():add(Class.make(J.WndSettings))
end

-- ---------- SupportButton ----------

SupportButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.TitleScene$SupportButton", J.StyledButton)
TitleScene.SupportButton = SupportButton

function SupportButton:init(type: any, label: string)
	J.StyledButton.init(self, type, label)
	self:icon(J.Icons.get(J.Icons.GOLD))
	self:textColor(J.Window.TITLE_COLOR)
end

function SupportButton:onClick()
	J.ShatteredPixelDungeon.switchNoFade(J.SupporterScene)
end

return TitleScene
