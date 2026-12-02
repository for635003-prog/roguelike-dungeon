-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/HeroSelectScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The hero picker. The private inner classes are HeroSelectScene.HeroBtn, GameOptions and
-- GameOptions' WndRandomize, each made with the scene it belongs to. Differences:
-- - The heroes' splash JPGs are not baked (only the original's PNGs are, tools/assets/bake.py), so
--   setSelectedHero takes the original's own catch path for a splash that fails to load: the solid
--   0xFF2d2f31 texture framed 800x450, the size of every splash.
-- - Hover texts ask WndKeyBindings' and WndChallenges' messages by their keys.
-- - The daily button's clock: Game.realTime and java.util.Date's UTC "HH:mm:ss".

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local HeroSelectScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.HeroSelectScene", PixelScene)

local HeroBtn: any, GameOptions: any, WndRandomize: any

local heroWasRandomized = true
local chalWasRandomized = false

local function rankingsTotal(): number
	return J.Rankings.INSTANCE.totalNumber
end

function HeroSelectScene:init()
	PixelScene.init(self)
	self.background = nil
	self.fadeLeft = nil
	self.fadeRight = nil
	self.btnFade = nil -- only on landscape

	-- fading UI elements
	self.title = nil
	self.heroBtns = Class.make(J.ArrayList)
	self.heroName = nil -- only on landscape
	self.heroDesc = nil -- only on landscape
	self.startBtn = nil
	self.infoButton = nil
	self.btnOptions = nil
	self.optionsPane = nil
	self.btnExit = nil

	self.insets = nil
	self.bottomLift = 0
	self.uiAlpha = 0
end

function HeroSelectScene:create()
	PixelScene.create(self)

	local Dungeon, Badges, Camera, Game, Messages = J.Dungeon, J.Badges, J.Camera, J.Game, J.Messages
	local Icons, Window, SPDSettings, GamesInProgress = J.Icons, J.Window, J.SPDSettings, J.GamesInProgress
	local StyledButton, IconButton, TextureCache = J.StyledButton, J.IconButton, J.TextureCache
	local SPD = J.ShatteredPixelDungeon

	Dungeon.hero = nil

	Badges.loadGlobal()
	J.Journal.loadGlobal()

	local insets = Game.platform:getSafeInsets(J.PlatformSupport.INSET_BLK):scale(f32(1 / PixelScene.defaultZoom))
	self.insets = insets

	local w = f32(f32(Camera.main.width - insets.left) - insets.right)
	local h = f32(f32(Camera.main.height - insets.top) - insets.bottom)

	local background = Class.make(J.Image, TextureCache.createSolid(0xFF2d2f31), 0, 0, 800, 450)
	background.update = function(bg: any)
		if GamesInProgress.selectedClass ~= nil then
			if bg.rm > 1 then
				bg.rm = f32(bg.rm - Game.elapsed)
				bg.gm = bg.rm
				bg.bm = bg.rm
			else
				bg.rm, bg.gm, bg.bm = 1, 1, 1
			end
		end
	end
	background.scale:set(f32(Camera.main.height / background._height))

	background.x = f32(f32(Camera.main.width - f32(background:width())) / 2)
	background.y = f32(f32(Camera.main.height - f32(background:height())) / 2)
	PixelScene.align(background)
	self.background = background
	self:add(background)

	local fadeLeft = Class.make(J.Image, TextureCache.createGradient(0xFF000000, 0xFF000000, 0x00000000))
	fadeLeft.x = f32(background.x - 2)
	fadeLeft.scale:set(3, f32(background:height()))
	self.fadeLeft = fadeLeft
	self:add(fadeLeft)

	local fadeRight = Class.make(J.Image, fadeLeft)
	fadeRight.x = f32(f32(background.x + f32(background:width())) + 2)
	fadeRight.y = f32(background.y + f32(background:height()))
	fadeRight.angle = 180
	self.fadeRight = fadeRight
	self:add(fadeRight)

	local title = PixelScene.renderTextBlock(Messages.get(self, "title"), 12)
	title:hardlight(Window.TITLE_COLOR)
	PixelScene.align(title)
	self.title = title
	self:add(title)

	local startBtn = Class.make(StyledButton, J.Chrome.Type.GREY_BUTTON_TR, "")
	startBtn.onClick = function(b: any)
		StyledButton.onClick(b)

		if GamesInProgress.selectedClass == nil then
			return
		end

		Dungeon.hero = nil
		Dungeon.daily = false
		Dungeon.dailyReplay = false
		Dungeon.initSeed()
		J.ActionIndicator.clearAction()
		J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND

		Game.switchScene(J.InterlevelScene)
	end
	startBtn:icon(Icons.get(Icons.ENTER))
	startBtn:setSize(80, 21)
	startBtn:textColor(Window.TITLE_COLOR)
	self.startBtn = startBtn
	self:add(startBtn)
	startBtn.visible = false
	startBtn.active = false

	local infoButton = Class.make(IconButton, Icons.get(Icons.INFO))
	infoButton.onClick = function(b: any)
		IconButton.onClick(b)
		local cls = GamesInProgress.selectedClass
		if cls ~= nil then
			local info = Class.make(J.WndHeroInfo, GamesInProgress.selectedClass)
			if PixelScene.landscape() then
				info:offset(Jm.toInt(f32(w / 6)), 0)
			end
			SPD.scene():addToFront(info)
		end
	end
	infoButton.hoverText = function(_b: any): string?
		return Messages.titleCase(Messages.get(J.WndKeyBindings, "hero_info"))
	end
	infoButton.visible = false
	infoButton.active = false
	infoButton:setSize(20, 21)
	self.infoButton = infoButton
	self:add(infoButton)

	for _, cl in J.HeroClass.values() do
		local button = Class.make(HeroBtn, self, cl)
		self:add(button)
		self.heroBtns:add(button)
	end

	local optionsPane = Class.make(GameOptions, self)
	optionsPane.visible = false
	optionsPane.active = false
	optionsPane:layout()
	self.optionsPane = optionsPane
	self:add(optionsPane)

	local btnOptions = Class.make(IconButton, Icons.get(Icons.PREFS))
	btnOptions.onClick = function(b: any)
		IconButton.onClick(b)
		optionsPane.visible = not optionsPane.visible
		optionsPane.active = not optionsPane.active
	end
	btnOptions.onPointerDown = function(b: any)
		IconButton.onPointerDown(b)
	end
	btnOptions.onPointerUp = function(_b: any)
		self:updateOptionsColor()
	end
	btnOptions.hoverText = function(_b: any): string?
		return Messages.get(HeroSelectScene, "options")
	end
	self.btnOptions = btnOptions
	self:updateOptionsColor()
	btnOptions.visible = false

	if not SPDSettings.intro() then
		self:add(btnOptions)
	end

	if not Badges.isUnlocked(Badges.Badge.VICTORY) and not J.DeviceCompat.isDebug() then
		Dungeon.challenges = 0
		SPDSettings.challenges(0)
		SPDSettings.customSeed("")
	end

	local heroBtns = self.heroBtns
	if PixelScene.landscape() then
		local leftArea = math.max(100, f32(w / 3))
		local uiHeight = math.min(f32(h - 20), 300)
		local uiSpacing = f32(f32(uiHeight - 120) / 2)

		if uiHeight >= 160 then
			uiSpacing = f32(uiSpacing - 5)
		end
		if uiHeight >= 180 then
			uiSpacing = f32(uiSpacing - 6)
		end

		background.x = f32(background.x + f32(insets.left + f32(leftArea / 6)))

		local fadeLeftScale = f32(f32(47 * f32(leftArea - background.x)) / leftArea)
		fadeLeft.scale = Class.make(J.PointF, f32(3 + math.max(0, fadeLeftScale)), f32(background:height()))

		title:setPos(f32(insets.left + f32(f32(leftArea - title:width()) / 2)), f32(f32(h - uiHeight) / 2))
		PixelScene.align(title)

		local btnWidth = HeroBtn.MIN_WIDTH + 15
		local btnHeight = HeroBtn.HEIGHT
		if uiHeight >= 180 then
			btnHeight += 6
		end

		local cols = Jm.toInt(math.ceil(f32(heroBtns:size() / 2)))
		local curX = f32(insets.left + f32(f32(f32(leftArea - btnWidth * cols) + (cols - 1)) / 2))
		local curY = f32(title:bottom() + uiSpacing)

		local count = 0
		for _, button in heroBtns do
			button:setRect(curX, curY, btnWidth, btnHeight)
			PixelScene.align(button)
			curX = f32(curX + (btnWidth + 1))
			count += 1
			if count >= (1 + heroBtns:size()) // 2 then
				curX = f32(curX - (btnWidth * count + count))
				curY = f32(curY + (btnHeight + 1))
				if heroBtns:size() % 2 ~= 0 then
					curX = f32(curX + f32(btnWidth / 2))
				end
				count = 0
			end
		end

		local heroName = PixelScene.renderTextBlock(9)
		heroName:setPos(insets.left, f32(heroBtns:get(heroBtns:size() - 1):bottom() + 5))
		self.heroName = heroName
		self:add(heroName)

		local heroDesc
		if uiHeight >= 160 then
			heroDesc = PixelScene.renderTextBlock(6)
		else
			heroDesc = PixelScene.renderTextBlock(5)
		end
		heroDesc:align(J.RenderedTextBlock.CENTER_ALIGN)
		heroDesc:setPos(insets.left, f32(heroName:bottom() + 5))
		self.heroDesc = heroDesc
		self:add(heroDesc)

		startBtn:text(Messages.titleCase(Messages.get(self, "start")))
		startBtn:setSize(f32(startBtn:reqWidth() + 8), 21)
		startBtn:setPos(
			f32(insets.left + f32(f32(leftArea - startBtn:width()) / 2)),
			f32(f32(title:top() + uiHeight) - startBtn:height())
		)
		PixelScene.align(startBtn)

		local btnFade = Class.make(IconButton, Icons.CHEVRON:get())
		btnFade.onClick = function(b: any)
			b:enable(false)
			local tweener = Class.make(J.Tweener, b.parent, 0.5)
			tweener.updateValues = function(_t: any, progress: number)
				self.uiAlpha = f32(1 - progress)
				self:updateFade()
			end
			b.parent:add(tweener)
		end
		btnFade:icon():originToCenter()
		btnFade:icon().angle = 270
		btnFade.visible = false
		btnFade.active = false
		btnFade:setRect(f32(startBtn:left() - 20), startBtn:top(), 20, 21)
		PixelScene.align(btnFade)
		self.btnFade = btnFade
		self:add(btnFade)

		btnOptions:setRect(startBtn:right(), startBtn:top(), 20, 21)
		optionsPane:setPos(btnOptions:right(), f32(f32(btnOptions:top() - optionsPane:height()) - 2))
		PixelScene.align(optionsPane)
	else
		background.visible = false

		local btnWidth = HeroBtn.MIN_WIDTH

		local curX = f32(insets.left + f32(f32(w - btnWidth * heroBtns:size()) / 2))
		if curX > 0 then
			btnWidth = Jm.toInt(f32(btnWidth + math.min(f32(curX / f32(heroBtns:size() / 2)), 15)))
			curX = f32(insets.left + f32(f32(w - btnWidth * heroBtns:size()) / 2))
		end
		-- Roblox: the original runs the row 3 px past the bottom edge, which on a phone with no bottom
		-- inset cuts the buttons' frames (owner, 2026-12-02); lifted to show them whole (#190)
		local lift = if insets.bottom > 0 or not J.Rebrand.ON then 0 else HeroBtn.BOTTOM_LIFT
		self.bottomLift = lift
		local curY = f32(f32(f32(f32(insets.top + h) - HeroBtn.HEIGHT) + 3) - lift)

		for _, button in heroBtns do
			button:setRect(curX, curY, btnWidth, f32(HeroBtn.HEIGHT + insets.bottom))
			curX = f32(curX + btnWidth)
		end

		-- add a darkening bar along bottom
		if insets.bottom > 0 then
			local bar =
				Class.make(J.SkinnedBlock, Camera.main.width, insets.bottom, TextureCache.createSolid(0xAA000000))
			bar.y = f32(h + insets.top)
			self:add(bar)

			local blocker =
				Class.make(J.PointerArea, 0, f32(Camera.main.width - insets.bottom), Camera.main.width, insets.bottom)
			self:add(blocker)
		end

		title:setPos(
			f32(insets.left + f32(f32(w - title:width()) / 2)),
			f32(f32(insets.top + f32(f32(f32(h - HeroBtn.HEIGHT) - title:height()) - 4)) - lift)
		)

		btnOptions:setRect(f32(heroBtns:get(0):left() + 16), Camera.main.height - HeroBtn.HEIGHT - 16 - lift, 20, 21)
		optionsPane:setPos(heroBtns:get(0):left(), 0)
	end

	local btnExit = Class.make(J.ExitButton)
	local ofs = if PixelScene.landscape() then 0 else 4
	btnExit:setPos(Camera.main.width - btnExit:width() - ofs, ofs)
	self.btnExit = btnExit
	self:add(btnExit)
	btnExit.visible = not SPDSettings.intro()
	btnExit.active = btnExit.visible

	local PointerEvent = J.PointerEvent
	local fadeResetter = Class.make(J.PointerArea, 0, 0, Camera.main.width, Camera.main.height)
	fadeResetter.onSignal = function(a: any, event: any): boolean
		if event ~= nil and event.type == PointerEvent.Type.UP then
			if self.uiAlpha == 0 and PixelScene.landscape() then
				local tweener = Class.make(J.Tweener, a.parent, 0.5)
				tweener.updateValues = function(_t: any, progress: number)
					self.uiAlpha = progress
					self:updateFade()
				end
				tweener.onComplete = function(_t: any)
					self:resetFade()
				end
				a.parent:add(tweener)
			else
				self:resetFade()
			end
		end
		return false
	end
	self:add(fadeResetter)
	self:resetFade()

	if GamesInProgress.selectedClass ~= nil then
		self:setSelectedHero(GamesInProgress.selectedClass)
	end

	if Badges.isUnlocked(Badges.Badge.VICTORY) and not SPDSettings.victoryNagged() then
		SPDSettings.victoryNagged(true)
		self:add(Class.make(J.WndVictoryCongrats))
	end

	self:fadeIn()
end

function HeroSelectScene:updateOptionsColor()
	local SPDSettings = J.SPDSettings
	if SPDSettings.customSeed() ~= "" then
		self.btnOptions:icon():hardlight(1, 1.5, f32(0.67))
	elseif SPDSettings.challenges() ~= 0 then
		self.btnOptions:icon():hardlight(2, f32(1.33), 0.5)
	else
		self.btnOptions:icon():resetColor()
	end
end

function HeroSelectScene:setSelectedHero(cl: any)
	local GamesInProgress, Camera, Messages, Window = J.GamesInProgress, J.Camera, J.Messages, J.Window
	local insets, background = self.insets, self.background
	GamesInProgress.selectedClass = cl
	GamesInProgress.randomizedClass = false

	-- loading these big jpgs fails sometimes, so we have a catch for it
	local ok, err = pcall(function()
		background:texture(cl:splashArt())
	end)
	if not ok then
		J.Game.reportException(err)
		background:texture(J.TextureCache.createSolid(0xFF2d2f31))
		background:frame(0, 0, 800, 450)
	end
	background.visible = true
	background:hardlight(1.5, 1.5, 1.5)

	local leftPortion = math.max(100, f32(f32(f32(Camera.main.width - insets.left) - insets.right) / 3))

	local startBtn, infoButton, btnOptions = self.startBtn, self.infoButton, self.btnOptions
	if PixelScene.landscape() then
		local heroName, heroDesc = self.heroName, self.heroDesc
		heroName:text(Messages.titleCase(cl:title()))
		heroName:hardlight(Window.TITLE_COLOR)
		heroName:setPos(f32(insets.left + f32(f32(f32(leftPortion - heroName:width()) - 20) / 2)), heroName:top())
		PixelScene.align(heroName)

		heroDesc:text(cl:shortDesc())
		heroDesc:maxWidth(80)
		heroDesc:setPos(f32(insets.left + f32(f32(leftPortion - heroDesc:width()) / 2)), f32(heroName:bottom() + 5))
		PixelScene.align(heroDesc)

		while startBtn:top() < heroDesc:bottom() do
			heroDesc:maxWidth(heroDesc:maxWidth() + 10)
			heroDesc:setPos(
				math.max(insets.left, f32(f32(leftPortion - heroDesc:width()) / 2)),
				f32(heroName:bottom() + 5)
			)
			PixelScene.align(heroDesc)
		end

		self.btnFade.visible = true
		self.btnFade.active = true

		startBtn.visible = true
		startBtn.active = true

		infoButton.visible = true
		infoButton.active = true
		infoButton:setPos(heroName:right(), f32(heroName:top() + f32(f32(heroName:height() - infoButton:height()) / 2)))
		PixelScene.align(infoButton)

		btnOptions.visible = not J.SPDSettings.intro()
		btnOptions.active = btnOptions.visible
	else
		self.title.visible = false

		startBtn.visible = true
		startBtn.active = true
		startBtn:text(Messages.titleCase(cl:title()))
		startBtn:setSize(f32(startBtn:reqWidth() + 8), 21)

		startBtn:setPos(
			f32(f32(Camera.main.width - startBtn:width()) / 2),
			f32(
				f32(f32(f32(f32(Camera.main.height - insets.bottom) - HeroBtn.HEIGHT) + 2) - startBtn:height())
					- self.bottomLift
			)
		)
		PixelScene.align(startBtn)

		infoButton.visible = true
		infoButton.active = true
		infoButton:setPos(startBtn:right(), startBtn:top())

		btnOptions.visible = not J.SPDSettings.intro()
		btnOptions.active = btnOptions.visible
		btnOptions:setPos(f32(startBtn:left() - btnOptions:width()), startBtn:top())

		self.optionsPane:setPos(self.heroBtns:get(0):left(), f32(f32(startBtn:top() - self.optionsPane:height()) - 2))
		PixelScene.align(self.optionsPane)
	end

	self:updateOptionsColor()
end

function HeroSelectScene:update()
	PixelScene.update(self)
	local SPDSettings, GamesInProgress, Game = J.SPDSettings, J.GamesInProgress, J.Game
	if SPDSettings.intro() and rankingsTotal() > 0 then
		SPDSettings.intro(false)
	end
	self.btnExit.visible = not SPDSettings.intro()
	self.btnExit.active = self.btnExit.visible
	-- do not fade when a window is open
	for _, v in self.members:toArray() do
		if Class.isA(v, J.Window) then
			self:resetFade()
		end
	end
	if not PixelScene.landscape() and GamesInProgress.selectedClass ~= nil then
		if self.uiAlpha > 0 then
			self.uiAlpha = f32(self.uiAlpha - f32(Game.elapsed / 4))
		end
		self:updateFade()
	end
end

function HeroSelectScene:updateFade()
	local Camera = J.Camera
	local alpha = J.GameMath.gate(0, self.uiAlpha, 1)
	self.title:alpha(alpha)
	for _, b in self.heroBtns do
		b:enable(alpha ~= 0)
		b:alpha(alpha)
	end
	if self.heroName ~= nil then
		self.heroName:alpha(alpha)
		self.heroDesc:alpha(alpha)
		self.btnFade:enable(alpha ~= 0)
		self.btnFade:icon():alpha(alpha)
	end
	local startBtn, btnExit, optionsPane = self.startBtn, self.btnExit, self.optionsPane
	startBtn:enable(alpha ~= 0)
	startBtn:alpha(alpha)
	btnExit:enable(btnExit.visible and alpha ~= 0)
	btnExit:icon():alpha(alpha)
	optionsPane.active = optionsPane.visible and alpha ~= 0
	optionsPane:alpha(alpha)
	self.btnOptions:enable(alpha ~= 0)
	self.btnOptions:icon():alpha(alpha)
	self.infoButton:enable(alpha ~= 0)
	self.infoButton:icon():alpha(alpha)

	local insets, background, fadeLeft, fadeRight = self.insets, self.background, self.fadeLeft, self.fadeRight
	if PixelScene.landscape() then
		local w = Jm.toInt(f32(f32(Camera.main.width - insets.left) - insets.right))

		background.x = f32(insets.left + f32(f32(w - f32(background:width())) / 2))

		local leftPortion = math.max(100, f32(w / 3))

		background.x = f32(background.x + f32(f32(leftPortion / 2) * alpha))

		local fadeLeftScale = f32(f32(47 * f32(leftPortion - f32(background.x - insets.left))) / leftPortion)
		fadeLeft.scale.x = f32(3 + f32(math.max(fadeLeftScale, 0) * alpha))
		fadeLeft.x = f32(background.x - 4)
		fadeRight.x = f32(f32(background.x + f32(background:width())) + 4)
	end

	fadeLeft.x = f32(background.x - 5)
	fadeRight.x = f32(f32(background.x + f32(background:width())) + 5)

	fadeLeft.visible = background.x > 0 or (alpha > 0 and PixelScene.landscape())
	fadeRight.visible = f32(background.x + f32(background:width())) < Camera.main.width
end

function HeroSelectScene:resetFade()
	-- starts fading after 4 seconds, fades over 4 seconds.
	self.uiAlpha = 2
	self:updateFade()
end

function HeroSelectScene:onBackPressed()
	if self.btnExit.active then
		J.ShatteredPixelDungeon.switchScene(J.TitleScene)
	else
		PixelScene.onBackPressed(self)
	end
end

-- ---------- HeroBtn ----------

HeroBtn = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.HeroSelectScene$HeroBtn", J.StyledButton)
HeroSelectScene.HeroBtn = HeroBtn

HeroBtn.MIN_WIDTH = 20
HeroBtn.HEIGHT = 24
-- Roblox: how far the portrait row is raised from the original's place (#190)
HeroBtn.BOTTOM_LIFT = 5

-- new HeroBtn(cl), an inner class of the scene that makes it
function HeroBtn:init(scene: any, cl: any)
	J.StyledButton.init(self, J.Chrome.Type.GREY_BUTTON_TR, "")
	self.scene = scene

	self.cl = cl

	self:icon(Class.make(J.Image, cl:spritesheet(), 0, 90, 12, 15))
end

function HeroBtn:update()
	J.StyledButton.update(self)
	local cl = self.cl
	if cl ~= J.GamesInProgress.selectedClass then
		if not cl:isUnlocked() then
			self._icon:brightness(f32(0.1))
		else
			self._icon:brightness(f32(0.6))
		end
	else
		self._icon:brightness(1)
	end
end

function HeroBtn:onClick()
	J.StyledButton.onClick(self)

	local cl, SPD = self.cl, J.ShatteredPixelDungeon
	if not cl:isUnlocked() then
		-- Roguelike Dungeon: a locked hero's message offers its game pass and the all-heroes pass
		-- when one can be bought (src/shared/HeroPasses)
		local offers = J.HeroPasses.offers(cl:name())
		if #offers == 0 then
			SPD.scene():addToFront(Class.make(J.WndMessage, cl:unlockMsg()))
			return
		end
		local labels = {}
		for i, offer in offers do
			local key = if offer.key == "ALL" then "roguelike.heroes.all" else "roguelike.heroes.unlock"
			labels[i] = J.Messages.get(key, offer.price)
		end
		local scene = self.scene
		local wnd = Class.makeWith(J.WndOptions, {
			onSelect = function(_wnd: any, index: number)
				J.HeroPasses.buy(offers[index + 1].key, function(bought: boolean)
					if bought and cl:isUnlocked() and SPD.scene() == scene then
						scene:setSelectedHero(cl)
					end
				end)
			end,
		}, J.Messages.titleCase(cl:title()), cl:unlockMsg(), table.unpack(labels))
		SPD.scene():addToFront(wnd)
	elseif J.GamesInProgress.selectedClass == cl then
		local w = Class.make(J.WndHeroInfo, cl)
		if PixelScene.landscape() then
			w:offset(J.Camera.main.width // 6, 0)
		end
		SPD.scene():addToFront(w)
	else
		self.scene:setSelectedHero(cl)
	end
end

function HeroBtn:layout()
	J.StyledButton.layout(self)
	-- if we're super tall (i.e. rendering into display inset) then put hero at the top
	if self._height > 30 then
		self._icon.y = f32(self.y + f32(f32(HeroBtn.HEIGHT - f32(self._icon:height())) / 2))
	end
end

-- ---------- GameOptions ----------

GameOptions = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.HeroSelectScene$GameOptions", J.Component)
HeroSelectScene.GameOptions = GameOptions

local SECOND = 1000
local MINUTE = 60 * SECOND
local HOUR = 60 * MINUTE
local DAY = 24 * HOUR

-- SimpleDateFormat("HH:mm:ss") in UTC of a Date of `ms` milliseconds
local function hhmmss(ms: number): string
	local secs = ms // 1000
	return string.format("%02d:%02d:%02d", (secs // 3600) % 24, (secs // 60) % 60, secs % 60)
end

-- new GameOptions(), an inner class of the scene: Java sets the outer scene before the
-- constructor runs, so createChildren reaches it
function GameOptions:init(scene: any)
	self.scene = scene
	J.Component.init(self)
end

function GameOptions:createChildren()
	local Chrome, Messages, Icons, SPDSettings, Badges = J.Chrome, J.Messages, J.Icons, J.SPDSettings, J.Badges
	local StyledButton, SPD, DeviceCompat = J.StyledButton, J.ShatteredPixelDungeon, J.DeviceCompat
	local scene = self.scene

	self.bg = Chrome.get(Chrome.Type.GREY_BUTTON_TR)
	self:add(self.bg)

	self.buttons = Class.make(J.ArrayList)
	self.spacers = Class.make(J.ArrayList)
	local seedButton = Class.make(StyledButton, Chrome.Type.BLANK, Messages.get(HeroSelectScene, "custom_seed"), 6)
	seedButton.onClick = function(b: any)
		if not Badges.isUnlocked(Badges.Badge.VICTORY) and not DeviceCompat.isDebug() then
			SPD.scene():addToFront(
				Class.make(
					J.WndTitledMessage,
					Icons.get(Icons.SEED),
					Messages.get(HeroSelectScene, "custom_seed"),
					Messages.get(HeroSelectScene, "custom_seed_nowin")
				)
			)
			return
		end

		local existingSeedtext = SPDSettings.customSeed()
		local wnd = Class.make(
			J.WndTextInput,
			Messages.get(HeroSelectScene, "custom_seed_title"),
			Messages.get(HeroSelectScene, "custom_seed_desc"),
			existingSeedtext,
			20,
			false,
			Messages.get(HeroSelectScene, "custom_seed_set"),
			Messages.get(HeroSelectScene, "custom_seed_clear")
		)
		wnd.onSelect = function(_w: any, positive: boolean, text: string)
			local DungeonSeed = J.DungeonSeed
			text = DungeonSeed.formatText(text)
			local seed = DungeonSeed.convertFromText(text)

			if positive and seed ~= -1 then
				for _, info in J.GamesInProgress.checkAll() do
					if info.customSeed == "" and info.seed == seed then
						SPDSettings.customSeed("")
						b._icon:resetColor()
						SPD.scene()
							:addToFront(
								Class.make(J.WndMessage, Messages.get(HeroSelectScene, "custom_seed_duplicate"))
							)
						return
					end
				end

				SPDSettings.customSeed(text)
				b._icon:hardlight(1, 1.5, f32(0.67))
			else
				SPDSettings.customSeed("")
				b._icon:resetColor()
			end
			scene:updateOptionsColor()
		end
		SPD.scene():addToFront(wnd)
	end
	seedButton.leftJustify = true
	seedButton:icon(Icons.get(Icons.SEED))
	if SPDSettings.customSeed() ~= "" then
		seedButton:icon():hardlight(1, 1.5, f32(0.67))
	end
	self.buttons:add(seedButton)
	self:add(seedButton)

	local dailyButton = Class.make(StyledButton, Chrome.Type.BLANK, Messages.get(HeroSelectScene, "daily"), 6)
	dailyButton.onClick = function(b: any)
		StyledButton.onClick(b)
		local Game = J.Game

		if not Badges.isUnlocked(Badges.Badge.VICTORY) and not DeviceCompat.isDebug() then
			SPD.scene():addToFront(
				Class.make(
					J.WndTitledMessage,
					Icons.get(Icons.CALENDAR),
					Messages.get(HeroSelectScene, "daily"),
					Messages.get(HeroSelectScene, "daily_nowin")
				)
			)
			return
		end

		local diff = (SPDSettings.lastDaily() + DAY) - Game.realTime
		if diff > 24 * HOUR then
			SPD.scene():addToFront(
				Class.make(
					J.WndMessage,
					Messages.get(HeroSelectScene, "daily_unavailable_long", Jm.idiv(diff, DAY) + 1)
				)
			)
			return
		end

		for _, game in J.GamesInProgress.checkAll() do
			if game.daily then
				SPD.scene():addToFront(Class.make(J.WndMessage, Messages.get(HeroSelectScene, "daily_existing")))
				return
			end
		end

		local icon = Icons.get(Icons.CALENDAR)
		if diff <= 0 then
			icon:hardlight(0.5, 1, 2)
		else
			icon:hardlight(1, 0.5, 2)
		end
		local wnd = Class.make(
			J.WndOptions,
			icon,
			Messages.get(HeroSelectScene, "daily"),
			if diff > 0
				then Messages.get(HeroSelectScene, "daily_repeat")
				else Messages.get(HeroSelectScene, "daily_desc"),
			Messages.get(HeroSelectScene, "daily_yes"),
			Messages.get(HeroSelectScene, "daily_no")
		)
		wnd.onSelect = function(_w: any, index: number)
			if index == 0 then
				local Dungeon = J.Dungeon
				if diff <= 0 then
					local time = Game.realTime - (Game.realTime % DAY)

					-- earliest possible daily for v4.0 is Apr 01 2026
					-- which is 20,544 days after Jan 1 1970
					time = math.max(time, 20544 * DAY)

					SPDSettings.lastDaily(time)
					Dungeon.dailyReplay = false
				else
					Dungeon.dailyReplay = true
				end

				Dungeon.hero = nil
				Dungeon.daily = true
				Dungeon.initSeed()
				J.ActionIndicator.clearAction()
				J.InterlevelScene.mode = J.InterlevelScene.Mode.DESCEND

				Game.switchScene(J.InterlevelScene)
			end
		end
		SPD.scene():addToFront(wnd)
	end
	dailyButton.timeToUpdate = 0
	dailyButton.update = function(b: any)
		StyledButton.update(b)
		local Game = J.Game

		if Game.realTime > b.timeToUpdate and b.visible then
			local diff = (SPDSettings.lastDaily() + DAY) - Game.realTime

			if diff > 0 then
				if diff > 30 * HOUR then
					b:text("30:00:00+")
				else
					b:text(hhmmss(diff))
				end
				b.timeToUpdate = Game.realTime + SECOND
			else
				b:text(Messages.get(HeroSelectScene, "daily"))
				b.timeToUpdate = math.huge
			end
		end
	end
	dailyButton.leftJustify = true
	dailyButton:icon(Icons.get(Icons.CALENDAR))
	self:add(dailyButton)
	self.buttons:add(dailyButton)

	local challengeButton = Class.make(StyledButton, Chrome.Type.BLANK, Messages.get(J.WndChallenges, "title"), 6)
	challengeButton.onClick = function(b: any)
		if not Badges.isUnlocked(Badges.Badge.VICTORY) and not DeviceCompat.isDebug() then
			SPD.scene():addToFront(
				Class.make(
					J.WndTitledMessage,
					Icons.get(Icons.CHALLENGE_GREY),
					Messages.get(J.WndChallenges, "title"),
					Messages.get(HeroSelectScene, "challenges_nowin")
				)
			)
			return
		end

		local wnd = Class.make(J.WndChallenges, SPDSettings.challenges(), true)
		wnd.onBackPressed = function(w: any)
			J.WndChallenges.onBackPressed(w)
			b:icon(Icons.get(if SPDSettings.challenges() > 0 then Icons.CHALLENGE_COLOR else Icons.CHALLENGE_GREY))
			scene:updateOptionsColor()
		end
		SPD.scene():addToFront(wnd)
	end
	challengeButton.leftJustify = true
	challengeButton:icon(
		Icons.get(if SPDSettings.challenges() > 0 then Icons.CHALLENGE_COLOR else Icons.CHALLENGE_GREY)
	)
	self.challengeButton = challengeButton
	self:add(challengeButton)
	self.buttons:add(challengeButton)

	local unlockedCount = 0
	for _, cls in J.HeroClass.values() do
		if cls:isUnlocked() then
			unlockedCount += 1
		end
	end

	if unlockedCount >= 2 then
		local randomButton = Class.make(StyledButton, Chrome.Type.BLANK, Messages.get(HeroSelectScene, "randomize"), 6)
		randomButton.onClick = function(_b: any)
			if Badges.isUnlocked(Badges.Badge.VICTORY) or DeviceCompat.isDebug() then
				SPD.scene():addToFront(Class.make(WndRandomize, self))
			else
				local randomCls
				repeat
					randomCls = J.Random.element(J.HeroClass.values())
				until randomCls:isUnlocked()
				scene:setSelectedHero(randomCls)
				J.GamesInProgress.randomizedClass = true
			end
		end
		randomButton.leftJustify = true
		randomButton:icon(Icons.SHUFFLE:get())
		self.buttons:add(randomButton)
		self:add(randomButton)
	end

	for _ = 1, self.buttons:size() - 1 do
		local spc = Class.make(J.ColorBlock, 1, 1, 0xFF000000)
		self:add(spc)
		self.spacers:add(spc)
	end
end

function GameOptions:layout()
	J.Component.layout(self)

	local bg = self.bg
	bg.x = self.x
	bg.y = self.y

	local width = 0
	for _, btn in self.buttons do
		if width < btn:reqWidth() then
			width = Jm.toInt(btn:reqWidth())
		end
	end
	width += bg:marginHor()

	local top = Jm.toInt(self.y) + bg:marginTop() - 1
	local i = 0
	for _, btn in self.buttons do
		btn:setRect(f32(self.x + bg:marginLeft()), top, width - bg:marginHor(), 16)
		top = Jm.toInt(btn:bottom())
		if i < self.spacers:size() then
			local spc = self.spacers:get(i)
			spc:size(btn:width(), 1)
			spc.x = btn:left()
			spc.y = J.PixelScene.align(f32(btn:bottom() - 0.5))
			i += 1
		end
	end

	self._width = width
	self._height = f32(f32(top + bg:marginBottom()) - self.y) - 1
	self._height = f32(self._height)
	bg:size(self._width, self._height)
end

function GameOptions:alpha(value: number)
	self.bg:alpha(value)

	for _, btn in self.buttons do
		btn:alpha(value)
	end

	for _, spc in self.spacers do
		spc:alpha(value)
	end
end

-- ---------- GameOptions.WndRandomize ----------

WndRandomize =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.HeroSelectScene$GameOptions$WndRandomize", J.Window)
GameOptions.WndRandomize = WndRandomize

-- new WndRandomize(), an inner class of the options pane that makes it
function WndRandomize:init(options: any)
	J.Window.init(self)
	local Messages, Challenges, SPDSettings = J.Messages, J.Challenges, J.SPDSettings
	local CheckBox, RedButton = J.CheckBox, J.RedButton
	local scene = options.scene

	local chkHero = Class.make(CheckBox, Messages.get(HeroSelectScene, "randomize_hero"))
	chkHero.checked = function(c: any, ...: any): boolean?
		if select("#", ...) == 0 then
			return CheckBox.checked(c)
		end
		local value = ...
		CheckBox.checked(c, value)
		heroWasRandomized = value
		return nil
	end
	chkHero:setRect(0, 0, 120, 16)
	chkHero:checked(heroWasRandomized)
	self:add(chkHero)

	local optChals: any
	local chkChals = Class.make(CheckBox, Messages.get(HeroSelectScene, "randomize_chals"))
	chkChals.checked = function(c: any, ...: any): boolean?
		if select("#", ...) == 0 then
			return CheckBox.checked(c)
		end
		local value = ...
		CheckBox.checked(c, value)
		optChals:enable(value)
		chalWasRandomized = value
		return nil
	end
	chkChals:setRect(0, 20, 120, 16)
	self:add(chkChals)

	local max = Challenges.MAX_CHALS
	optChals =
		Class.make(J.OptionSlider, Messages.get(HeroSelectScene, "randomize_chals_title"), "0", tostring(max), 0, max)
	optChals.onChange = function(_o: any)
		-- do nothing immediately
	end
	optChals:enable(false)
	optChals:setSelectedValue(Challenges.activeChallenges(SPDSettings.challenges()))
	optChals:setRect(0, 38, 120, 22)
	self:add(optChals)

	chkChals:checked(chalWasRandomized)

	local btnCancel = Class.make(RedButton, Messages.get(HeroSelectScene, "randomize_cancel"))
	btnCancel.onClick = function(b: any)
		RedButton.onClick(b)
		self:hide()
	end
	btnCancel:setRect(61, 64, 60, 16)
	self:add(btnCancel)

	local btnConfirm = Class.make(RedButton, Messages.get(HeroSelectScene, "randomize_confirm"))
	btnConfirm.onClick = function(b: any)
		RedButton.onClick(b)
		self:hide()

		local Random, Icons, SPD = J.Random, J.Icons, J.ShatteredPixelDungeon
		if chkChals:checked() then
			local chals = optChals:getSelectedValue()
			local chalMasks = Class.make(J.ArrayList)
			for i = 0, Challenges.MAX_CHALS - 1 do
				chalMasks:add(Jm.toInt(2 ^ i))
			end
			Random.shuffleList(chalMasks)
			local mask = 0
			for _ = 0, chals - 1 do
				mask += chalMasks:removeAt(0)
			end
			SPDSettings.challenges(mask)
			options.challengeButton:icon(
				Icons.get(if SPDSettings.challenges() > 0 then Icons.CHALLENGE_COLOR else Icons.CHALLENGE_GREY)
			)
			SPD.scene():addToFront(Class.make(J.WndChallenges, mask, false))
		end

		if chkHero:checked() then
			local randomCls
			repeat
				randomCls = Random.element(J.HeroClass.values())
			until randomCls:isUnlocked()
			scene:setSelectedHero(randomCls)
			J.GamesInProgress.randomizedClass = true
		else
			scene:setSelectedHero(J.GamesInProgress.selectedClass)
		end
	end
	btnConfirm:setRect(0, 64, 60, 16)
	self:add(btnConfirm)

	self:resize(120, Jm.toInt(btnConfirm:bottom()))
end

return HeroSelectScene
