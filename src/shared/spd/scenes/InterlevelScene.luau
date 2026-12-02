-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/scenes/InterlevelScene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The floor transition: the region splash, the loading text, the region intro story, and the
-- loader that saves, makes or loads the floor and switches to it, behind the fade phases.
-- Differences, each in docs/PORTING.md section 9:
-- - The loader thread is a coroutine started where the original starts its thread; nothing in it
--   yields, so it has finished before create() returns, as the original's thread has when it is
--   faster than the fade. `synchronized (thread)` disappears (section 7).
-- - The anonymous classes (the gradient Image whose update fades it, the Continue StyledButton,
--   the hide-story IconButton, the key listener, the Tweeners) are instances of their superclass
--   with the overridden methods on the instance (section 3).
-- - TitleBackground.reset, WndError and StartScene are other packages': asked for once ported.
-- - The ten-second levelgen report reads no stack trace (a coroutine has none to read): it is
--   reported with an empty trace.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local PixelScene = J.PixelScene
local InterlevelScene = Class.new("com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene", PixelScene)

-- slow fade on entering a new region
local SLOW_FADE = f32(1) -- .33 in, 1.33 steady, .33 out, 2 seconds total
-- norm fade when loading, falling, returning, or descending to a new floor
local NORM_FADE = f32(0.67) -- .33 in, .67 steady, .33 out, 1.33 seconds total
-- fast fade when ascending, or descending to a floor you've been on
local FAST_FADE = f32(0.5) -- .33 in, .33 steady, .33 out, 1 second total

local fadeTime = 0

InterlevelScene.Mode = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene$Mode",
	{ "DESCEND", "ASCEND", "CONTINUE", "RESURRECT", "RETURN", "FALL", "RESET", "NONE" }
)
local Mode = InterlevelScene.Mode
InterlevelScene.mode = nil :: any

InterlevelScene.curTransition = nil :: any
InterlevelScene.returnDepth = 0
InterlevelScene.returnBranch = 0
InterlevelScene.returnPos = 0

InterlevelScene.fallIntoPit = false

local Phase = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.scenes.InterlevelScene$Phase",
	{ "FADE_IN", "STATIC", "FADE_OUT" }
)
InterlevelScene.Phase = Phase

-- the loader thread: a coroutine (nil when there is none, as the original's null)
local thread: thread? = nil
local loadError: any = nil

InterlevelScene.lastRegion = -1

local function threadAlive(): boolean
	return thread ~= nil and coroutine.status(thread :: thread) ~= "dead"
end

function InterlevelScene:init()
	PixelScene.init(self)
	self.phase = nil
	self.timeLeft = 0
	self.background = nil
	self.loadingText = nil
	self.storyMessage = nil
	self.storyBG = nil
	self.btnContinue = nil
	self.btnHideStory = nil
	self.waitingTime = 0
	self.insets = nil
	self.dots = 0
	self.textFadingIn = true
	self.inGameScene = true
end

-- for the specs: the private phase, timeLeft and fadeTime
function InterlevelScene:state(): (any, number, number)
	return self.phase, self.timeLeft, fadeTime
end

local runLoader: (any) -> ()
local makeStory: (any, number, number, number) -> ()

-- the original's branches, kept apart
-- selene: allow(if_same_then_else, empty_if)
function InterlevelScene:create()
	PixelScene.create(self)

	local Dungeon, GamesInProgress, Statistics, Assets, Random, Camera =
		J.Dungeon, J.GamesInProgress, J.Statistics, J.Assets, J.Random, J.Camera
	local mode = InterlevelScene.mode
	local loadingAsset
	local loadingDepth
	fadeTime = NORM_FADE

	local seed = Dungeon.seed
	if mode == Mode.CONTINUE then
		loadingDepth = GamesInProgress.check(GamesInProgress.curSlot).depth
		seed = GamesInProgress.check(GamesInProgress.curSlot).seed
	elseif mode == Mode.DESCEND then
		if Dungeon.hero == nil then
			loadingDepth = 1
			fadeTime = SLOW_FADE
		else
			if InterlevelScene.curTransition ~= nil then
				loadingDepth = InterlevelScene.curTransition.destDepth
			else
				loadingDepth = Dungeon.depth
			end
			if Statistics.deepestFloor >= loadingDepth then
				fadeTime = FAST_FADE
			elseif
				loadingDepth == 6
				or loadingDepth == 11
				or loadingDepth == 16
				or loadingDepth == 21
				or loadingDepth == 26
			then
				fadeTime = SLOW_FADE
			end
		end
	elseif mode == Mode.FALL then
		-- not accurate, but you can't ever fall into a new region
		loadingDepth = Dungeon.depth
	elseif mode == Mode.ASCEND then
		fadeTime = FAST_FADE
		if InterlevelScene.curTransition ~= nil then
			loadingDepth = InterlevelScene.curTransition.destDepth
		else
			loadingDepth = Dungeon.depth
		end
	elseif mode == Mode.RETURN then
		loadingDepth = InterlevelScene.returnDepth
	else
		loadingDepth = Dungeon.depth
	end

	-- flush the texture cache whenever moving between regions, helps reduce memory load
	local region = Jm.toInt(math.ceil(f32(loadingDepth / f32(5))))
	if region ~= InterlevelScene.lastRegion then
		J.TextureCache.clear()
		J.TitleBackground.reset()
		InterlevelScene.lastRegion = region
	end

	local loadingCenter = 400

	-- for portrait users, each run the splashes change what details they focus on
	Random.pushGenerator(seed + InterlevelScene.lastRegion)
	local lastRegion = InterlevelScene.lastRegion
	if lastRegion == 1 then
		loadingAsset = Assets.Splashes.SEWERS
		local r = Random.Int(2)
		if r == 0 then
			loadingCenter = 180 -- focus on rats and left side
		elseif r == 1 then
			loadingCenter = 485 -- focus on center pipe and door
		end
	elseif lastRegion == 2 then
		loadingAsset = Assets.Splashes.PRISON
		local r = Random.Int(3)
		if r == 0 then
			loadingCenter = 190 -- focus on left skeleton
		elseif r == 1 then
			loadingCenter = 402 -- focus on center arch
		end
	elseif lastRegion == 3 then
		loadingAsset = Assets.Splashes.CAVES
		local r = Random.Int(3)
		if r == 0 then
			loadingCenter = 340 -- focus on center gnoll groups
		elseif r == 1 then
			loadingCenter = 625 -- focus on right gnoll
		end
	elseif lastRegion == 4 then
		loadingAsset = Assets.Splashes.CITY
		local r = Random.Int(3)
		if r == 0 then
			loadingCenter = 275 -- focus on left bookcases
		elseif r == 1 then
			loadingCenter = 485 -- focus on center pathway
		end
	else
		loadingAsset = Assets.Splashes.HALLS
		local r = Random.Int(3)
		if r == 0 then
			loadingCenter = 145 -- focus on left arches
		elseif r == 1 then
			loadingCenter = 400 -- focus on ripper demon
		end
	end
	Random.popGenerator()

	local DeviceCompat = J.DeviceCompat
	if DeviceCompat.isDebug() then
		fadeTime = 0
	end

	self.insets = J.Game.platform:getSafeInsets(J.PlatformSupport.INSET_BLK):scale(f32(1 / PixelScene.defaultZoom))
	local insets = self.insets

	local main = Camera.main
	local w = Jm.toInt(f32(main.width - insets.left - insets.right))
	local h = Jm.toInt(f32(main.height - insets.top - insets.bottom))

	local Image, TextureCache, GameMath = J.Image, J.TextureCache, J.GameMath
	local background = Class.make(Image, loadingAsset)
	self.background = background
	background.scale:set(f32(main.height / background._height))

	if main.width >= background:width() then
		background.x = f32((main.width - background:width()) / f32(2))
	else
		background.x = f32(f32(main.width / f32(2)) - f32(loadingCenter * background.scale.x))
		background.x = GameMath.gate(f32(main.width - background:width()), background.x, 0)
	end
	background.y = f32((main.height - background:height()) / f32(2))
	PixelScene.align(background)
	self:add(background)

	local fadeLeft = Class.make(Image, TextureCache.createGradient(0xFF000000, 0xFF000000, 0x00000000))
	fadeLeft.x = background.x - 2
	fadeLeft.scale:set(3, background:height())
	fadeLeft.visible = background.x > 0
	self:add(fadeLeft)

	local fadeRight = Class.make(Image, fadeLeft)
	fadeRight.x = f32(background.x + background:width() + 2)
	fadeRight.y = f32(background.y + background:height())
	fadeRight.angle = 180
	fadeRight.visible = fadeLeft.visible
	self:add(fadeRight)

	local scene = self
	local im = Class.make(
		Image,
		TextureCache.createGradient(0x00000000, 0x00000000, 0x00000000, 0x00000000, 0x00000000, 0xFF000000)
	)
	im.update = function(i: any)
		Image.update(i)
		if InterlevelScene.lastRegion == 6 then
			i.aa = 1
		elseif scene.phase == Phase.FADE_IN then
			i.aa = math.max(0, f32(2 * f32(scene.timeLeft - f32(fadeTime - f32(0.333)))))
		elseif scene.phase == Phase.FADE_OUT then
			i.aa = math.max(0, f32(2 * f32(f32(0.333) - scene.timeLeft)))
		end
		-- else aa = 0;
	end
	im.angle = 90
	im.x = insets.left + w
	im.scale.x = f32(h / f32(5))
	im.scale.y = w
	self:add(im)
	self.im = im

	local text = J.Messages.get(Mode, mode:name())

	self.loadingText = PixelScene.renderTextBlock(text, 9)
	local loadingText = self.loadingText
	loadingText:setPos(insets.left + w - loadingText:width() - 12, insets.top + h - loadingText:height() - 6)
	PixelScene.align(loadingText)
	self:add(loadingText)

	if mode == Mode.DESCEND and InterlevelScene.lastRegion <= 5 and not DeviceCompat.isDebug() then
		if Dungeon.hero == nil or (loadingDepth > Statistics.deepestFloor and loadingDepth % 5 == 1) then
			makeStory(self, region, w, h)
		end
	end

	self.phase = Phase.FADE_IN
	self.timeLeft = fadeTime

	if thread == nil then
		runLoader(self)
	end
	self.waitingTime = 0
end

-- the region intro story of create(), with its Continue and hide buttons
makeStory = function(self: any, region: number, w: number, h: number)
	local Document, Messages, Icons, Camera = J.Document, J.Messages, J.Icons, J.Camera
	local StyledButton, IconButton, Tweener = J.StyledButton, J.IconButton, J.Tweener
	local insets = self.insets
	local scene = self

	local storyMessage = PixelScene.renderTextBlock(Document.INTROS:pageBody(region), 6)
	self.storyMessage = storyMessage
	storyMessage:maxWidth(if PixelScene.landscape() then 180 else 125)
	storyMessage:setPos(
		insets.left + f32((w - storyMessage:width()) / f32(2)),
		insets.top + f32((h - storyMessage:height()) / f32(2))
	)

	local storyBG = Class.make(J.ShadowBox)
	self.storyBG = storyBG
	storyBG:boxRect(
		storyMessage:left() - 10,
		storyMessage:top() - 10,
		storyMessage:width() + 20,
		storyMessage:height() + 20
	)
	storyBG:alpha(f32(0.8))
	self:add(storyBG)
	self:add(storyMessage)

	local btnContinue = Class.make(StyledButton, J.Chrome.Type.TOAST_TR, Messages.get(InterlevelScene, "continue"), 9)
	self.btnContinue = btnContinue
	btnContinue.onClick = function(_b: any)
		scene.phase = Phase.FADE_OUT
		scene.timeLeft = fadeTime

		btnContinue:enable(false)
		Document.INTROS:readPage(region)
	end
	btnContinue:icon(Icons.get(Icons.STAIRS))
	btnContinue:setSize(btnContinue:reqWidth() + 10, 22)
	btnContinue.visible = false
	btnContinue:enable(false)

	-- the fade of the story and its buttons, in (progress) or out (1 - progress)
	local function fadeTo(btnHideStory: any, alphaOf: (number) -> number): any
		local tween = Class.make(Tweener, scene.parent, f32(0.5))
		tween.updateValues = function(_t: any, progress: number)
			local uiAlpha = alphaOf(progress)
			btnContinue:alpha(uiAlpha)
			storyBG:alpha(f32(uiAlpha * f32(0.8)))
			storyMessage:alpha(uiAlpha)
			btnHideStory:icon():alpha(uiAlpha)
			scene.loadingText:alpha(uiAlpha)
			scene.im.am = uiAlpha
		end
		return tween
	end

	local btnHideStory: any
	J.KeyEvent.addKeyListener({
		onSignal = function(_l: any, keyEvent: any): boolean
			if not keyEvent.pressed and btnContinue.active then
				if btnHideStory.active and not btnHideStory:icon().visible then
					btnHideStory:setRect(btnContinue:right() + 2, btnContinue:top(), 20, 21)
					PixelScene.align(btnHideStory)
					btnHideStory:icon().visible = true
					btnHideStory.parent:add(fadeTo(btnHideStory, function(progress)
						return progress
					end))
				else
					scene.phase = Phase.FADE_OUT
					scene.timeLeft = fadeTime
					btnContinue:enable(false)
					Document.INTROS:readPage(region)
				end
				return true
			end
			return false
		end,
	})

	btnContinue:setPos(insets.left + f32((w - btnContinue:width()) / f32(2)), storyMessage:bottom() + 10)
	self:add(btnContinue)

	btnHideStory = Class.make(IconButton, Icons.get(Icons.CHEVRON))
	btnHideStory.onClick = function(b: any)
		if btnContinue:alpha() ~= 0 and btnContinue:alpha() ~= 1 then
			return
		end
		local icon = b._icon
		if icon.visible then
			b:enable(false)
			-- button is effectively screen-sized, but invisible
			local tween = fadeTo(b, function(progress)
				return f32(1 - progress)
			end)
			tween.target = b.parent
			tween.onComplete = function(t: any)
				Tweener.onComplete(t)
				b:setRect(0, 0, Camera.main.width, Camera.main.height)
				b:enable(true)
				icon.visible = false
			end
			b.parent:add(tween)
		else
			b:setRect(btnContinue:right() + 2, btnContinue:top(), 20, 21)
			PixelScene.align(b)
			icon.visible = true
			local tween = fadeTo(b, function(progress)
				return progress
			end)
			tween.target = b.parent
			b.parent:add(tween)
		end
	end
	btnHideStory.onPointerDown = function(b: any)
		if b._icon.visible then
			IconButton.onPointerDown(b)
		end
	end
	self.btnHideStory = btnHideStory
	btnHideStory:icon():originToCenter()
	btnHideStory:icon().angle = 180
	btnHideStory:setRect(btnContinue:right() + 2, btnContinue:top(), 20, 21)
	PixelScene.align(btnHideStory)
	btnHideStory:enable(false)
	self:add(btnHideStory)

	btnContinue:alpha(0)
	storyBG:alpha(0)
	storyMessage:alpha(0)
	btnHideStory:icon():alpha(0)
end

local afterLoading: (any) -> ()
local descend, fall, ascend, returnTo, restore, resurrect, reset

-- new Thread(){ run() }.start(): the loader, run as a coroutine
runLoader = function(self: any)
	local co = coroutine.create(function()
		local ok, err = pcall(function()
			J.Actor.fixTime()

			local mode = InterlevelScene.mode
			if mode == Mode.DESCEND then
				descend()
			elseif mode == Mode.ASCEND then
				ascend()
			elseif mode == Mode.CONTINUE then
				restore()
			elseif mode == Mode.RESURRECT then
				resurrect()
			elseif mode == Mode.RETURN then
				returnTo()
			elseif mode == Mode.FALL then
				fall()
			elseif mode == Mode.RESET then
				reset()
			end
		end)
		if not ok then
			loadError = err
		end

		if self.phase == Phase.STATIC and loadError == nil then
			afterLoading(self)
		end
	end)
	thread = co
	local ok, err = coroutine.resume(co)
	if not ok then
		error(debug.traceback(co, tostring(err)), 0)
	end
end

-- the original's branches, kept apart
-- selene: allow(if_same_then_else, empty_if)
function InterlevelScene:update()
	PixelScene.update(self)

	local Game, Camera, Messages, GameMath = J.Game, J.Camera, J.Messages, J.GameMath
	local mode = InterlevelScene.mode
	local btnContinue = self.btnContinue
	local loadingText = self.loadingText
	local insets = self.insets

	if btnContinue == nil or not btnContinue:isActive() then
		self.waitingTime = f32(self.waitingTime + Game.elapsed)
	end

	local period = f32(f32(2 * fadeTime) / f32(3))
	if mode ~= Mode.FALL and self.dots ~= math.ceil(f32(self.waitingTime / period)) then
		local text = Messages.get(Mode, mode:name())
		self.dots = Jm.toInt(math.ceil(f32(self.waitingTime / period))) % 3
		if self.dots == 2 then
			loadingText:text(text .. "..")
		elseif self.dots == 0 then
			loadingText:text(text .. "...")
		else
			loadingText:text(text .. ".")
		end
	end

	local main = Camera.main
	local w = Jm.toInt(f32(main.width - insets.left - insets.right))
	local h = Jm.toInt(f32(main.height - insets.top - insets.bottom))

	local phase = self.phase
	if phase == Phase.FADE_IN then
		loadingText:alpha(math.max(0, f32(fadeTime - f32(self.timeLeft - f32(0.333)))))
		self.timeLeft = f32(self.timeLeft - Game.elapsed)
		if self.timeLeft <= 0 then
			if not threadAlive() and loadError == nil then
				afterLoading(self)
			else
				self.phase = Phase.STATIC
			end
		end
	elseif phase == Phase.FADE_OUT then
		local background = self.background
		background.acc:set(0)
		background.speed:set(0)

		loadingText:alpha(math.min(1, f32(self.timeLeft + f32(0.333))))

		if btnContinue ~= nil then
			btnContinue:alpha(f32(self.timeLeft / fadeTime))
			self.storyMessage:alpha(btnContinue:alpha())
			self.storyBG:alpha(f32(btnContinue:alpha() * f32(0.8)))
			self.btnHideStory:icon():alpha(btnContinue:alpha())
		end

		self.timeLeft = f32(self.timeLeft - Game.elapsed)
		if self.timeLeft <= 0 then
			Game.switchScene(J.GameScene)
			J.KeyEvent.clearListeners() -- removes potential listener for continue
			thread = nil
			loadError = nil
		end
	elseif phase == Phase.STATIC then
		if btnContinue ~= nil and self.textFadingIn then
			btnContinue:alpha(math.min(1, f32(btnContinue:alpha() + Game.elapsed)))
			self.storyMessage:alpha(btnContinue:alpha())
			self.storyBG:alpha(f32(btnContinue:alpha() * f32(0.8)))
			self.btnHideStory:icon():alpha(btnContinue:alpha())

			if btnContinue:alpha() == 1 then
				self.textFadingIn = false
				self.btnHideStory:enable(true)
			end
		end

		-- slowly pan the background side to side in portait mode, if story text is displayed
		if btnContinue ~= nil and not self.textFadingIn and Game.width < Game.height then
			local background = self.background
			if background.speed:isZero() and background.acc:isZero() then
				background.acc.x = if background:center().x >= (w + insets.left) then -1 else 1
			else
				local margin = 25 - insets.left
				background.speed.x = GameMath.gate(-10, background.speed.x, 10)
				if background.acc.x > 0 and background.x >= -margin then
					background.acc.x = f32(-2.5)
				elseif background.acc.x < 0 and background.x + background:width() <= w + margin then
					background.acc.x = f32(2.5)
				end
			end
		end

		if loadError ~= nil then
			local errorMsg
			if Jm.catches(loadError, "FileNotFoundException") then
				errorMsg = Messages.get(self, "file_not_found")
			elseif Jm.catches(loadError, "IOException") then
				errorMsg = Messages.get(self, "io_error")
			elseif string.find(tostring(loadError), "old save", 1, true) then
				errorMsg = Messages.get(self, "io_error")
			else
				error(
					"fatal error occurred while moving between floors. Seed:"
						.. tostring(J.Dungeon.seed)
						.. " depth:"
						.. tostring(J.Dungeon.depth)
						.. "\n"
						.. tostring(loadError),
					0
				)
			end

			local wnd = Class.make(J.WndError, errorMsg)
			wnd.onBackPressed = function(wd: any)
				J.WndError.onBackPressed(wd)
				Game.switchScene(J.StartScene)
			end
			self:add(wnd)
			thread = nil
			loadError = nil
		elseif thread ~= nil and Jm.toInt(self.waitingTime) == 10 then
			self.waitingTime = 11
			J.ShatteredPixelDungeon.reportException(
				"waited more than 10 seconds on levelgen. Seed:"
					.. tostring(J.Dungeon.seed)
					.. " depth:"
					.. tostring(J.Dungeon.depth)
					.. " trace:"
			)
		end
	end

	if mode == Mode.FALL then
		local Random = J.Random
		loadingText:setPos(
			-- the randomization is effectively -2 to +2
			-- we don't use the generator stack as levelgen may be occurring
			-- and we don't want to accidentally use a seeded generator
			f32((w + insets.left - loadingText:width() - 4) + f32(4 * f32(Random.Float(false) - f32(0.5)))),
			f32((h + insets.top - loadingText:height() - 6) + f32(4 * f32(Random.Float(false) - f32(0.5))))
		)
		PixelScene.align(loadingText)
	end
end

afterLoading = function(self: any)
	local btnContinue = self.btnContinue
	if btnContinue ~= nil then
		btnContinue.visible = true
		local alpha = btnContinue:alpha()
		btnContinue:enable(true)
		btnContinue:alpha(alpha)
		self.phase = Phase.STATIC
	else
		self.phase = Phase.FADE_OUT
		self.timeLeft = fadeTime
	end
end

-- the original's branches, kept apart
-- selene: allow(if_same_then_else, empty_if)
descend = function()
	local Dungeon, GamesInProgress, Mob = J.Dungeon, J.GamesInProgress, J.Mob
	if Dungeon.hero == nil then
		Mob.clearHeldAllies()
		Dungeon.init()
		J.GameLog.wipe()

		-- When debugging, we may start a game at a later depth to quickly test something
		-- if this happens, the games quickly generates all prior levels on branch 0 first,
		-- which ensures levelgen consistency with a regular game that was played to that depth.
		if J.DeviceCompat.isDebug() then
			local trueDepth = Dungeon.depth
			local trueBranch = Dungeon.branch
			for i = 1, trueDepth + (if trueBranch == 0 then 0 else 1) - 1 do
				if not Dungeon.levelHasBeenGenerated(i, 0) then
					Dungeon.depth = i
					Dungeon.branch = 0
					Dungeon.level = Dungeon.newLevel()
					Dungeon.saveLevel(GamesInProgress.curSlot)
				end
			end
			Dungeon.depth = trueDepth
			Dungeon.branch = trueBranch
		end

		local level = Dungeon.newLevel()
		Dungeon.switchLevel(level, -1)
	else
		local curTransition = InterlevelScene.curTransition
		if curTransition.destBranch ~= Dungeon.branch and Dungeon.depth >= 16 and Dungeon.depth <= 20 then
			-- FIXME avoids holding allies when entering city quest area, this is very sloppy though
			-- perhaps holding allies could be a property of the transition?
		else
			Mob.holdAllies(Dungeon.level)
		end
		Dungeon.saveAll()

		local level
		Dungeon.depth = curTransition.destDepth
		Dungeon.branch = curTransition.destBranch

		if Dungeon.levelHasBeenGenerated(Dungeon.depth, Dungeon.branch) then
			level = Dungeon.loadLevel(GamesInProgress.curSlot)
		else
			level = Dungeon.newLevel()
		end

		local destTransition = level:getTransition(curTransition.destType)
		InterlevelScene.curTransition = nil
		Dungeon.switchLevel(level, destTransition:cell())
	end
end

-- TODO atm falling always just increments depth by 1, do we eventually want to roll it into the transition system?
fall = function()
	local Dungeon, GamesInProgress = J.Dungeon, J.GamesInProgress
	J.Mob.holdAllies(Dungeon.level)

	J.Buff.affect(Dungeon.hero, J.Chasm.Falling)
	Dungeon.saveAll()

	local level
	Dungeon.depth += 1
	if Dungeon.levelHasBeenGenerated(Dungeon.depth, Dungeon.branch) then
		level = Dungeon.loadLevel(GamesInProgress.curSlot)
	else
		level = Dungeon.newLevel()
	end
	Dungeon.switchLevel(level, level:fallCell(InterlevelScene.fallIntoPit))
end

-- the original's branches, kept apart
-- selene: allow(if_same_then_else, empty_if)
ascend = function()
	local Dungeon, GamesInProgress = J.Dungeon, J.GamesInProgress
	local curTransition = InterlevelScene.curTransition
	if curTransition.destBranch ~= Dungeon.branch and Dungeon.depth >= 16 and Dungeon.depth <= 20 then
		-- FIXME avoids holding allies when entering city quest area, this is very sloppy though
		-- perhaps holding allies could be a property of the transition?
	else
		J.Mob.holdAllies(Dungeon.level)
	end
	Dungeon.saveAll()

	local level
	Dungeon.depth = curTransition.destDepth
	Dungeon.branch = curTransition.destBranch

	if Dungeon.levelHasBeenGenerated(Dungeon.depth, Dungeon.branch) then
		level = Dungeon.loadLevel(GamesInProgress.curSlot)
	else
		level = Dungeon.newLevel()
	end

	local destTransition = level:getTransition(curTransition.destType)
	InterlevelScene.curTransition = nil
	Dungeon.switchLevel(level, destTransition:cell())
end

returnTo = function()
	local Dungeon, GamesInProgress = J.Dungeon, J.GamesInProgress
	J.Mob.holdAllies(Dungeon.level)
	Dungeon.saveAll()

	local level
	Dungeon.depth = InterlevelScene.returnDepth
	Dungeon.branch = InterlevelScene.returnBranch
	if Dungeon.levelHasBeenGenerated(Dungeon.depth, Dungeon.branch) then
		level = Dungeon.loadLevel(GamesInProgress.curSlot)
	else
		level = Dungeon.newLevel()
	end

	Dungeon.switchLevel(level, InterlevelScene.returnPos)
end

restore = function()
	local Dungeon, GamesInProgress = J.Dungeon, J.GamesInProgress
	J.Mob.clearHeldAllies()

	J.GameLog.wipe()

	Dungeon.loadGame(GamesInProgress.curSlot)
	if Dungeon.depth == -1 then
		Dungeon.depth = J.Statistics.deepestFloor
		Dungeon.switchLevel(Dungeon.loadLevel(GamesInProgress.curSlot), -1)
	else
		local level = Dungeon.loadLevel(GamesInProgress.curSlot)
		Dungeon.switchLevel(level, Dungeon.hero.pos)
	end
end

resurrect = function()
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local hero = Dungeon.hero
	J.Mob.holdAllies(Dungeon.level)

	local level
	if Dungeon.level.locked then
		local preservedItems = Dungeon.level:getItemsToPreserveFromSealedResurrect()

		hero:resurrect()
		level = Dungeon.newLevel()
		hero.pos = level:randomRespawnCell(hero)
		if hero.pos == -1 then
			hero.pos = level:entrance()
		end

		for _, i in preservedItems do
			local pos = level:randomRespawnCell(nil)
			if pos == -1 then
				pos = level:entrance()
			end
			level:drop(i, pos)
		end
		local pos = level:randomRespawnCell(nil)
		if pos == -1 then
			pos = level:entrance()
		end
		level:drop(Class.make(J.LostBackpack), pos)

		-- need to reset key replacement tracking as well
		local tracker = hero:buff(J.SkeletonKey.KeyReplacementTracker)
		if tracker ~= nil then
			tracker:clearDepth()
		end
	else
		level = Dungeon.level
		local BArray = J.BArray
		BArray.setFalse(level.heroFOV)
		BArray.setFalse(level.visited)
		BArray.setFalse(level.mapped)
		local invPos = hero.pos
		local tries = 0
		repeat
			hero.pos = level:randomRespawnCell(hero)
			tries += 1

		-- prevents spawning on traps or plants, prefers farther locations first
		until not (
				level.traps:get(hero.pos) ~= nil
				or (level.plants:get(hero.pos) ~= nil and tries < 500)
				or level:trueDistance(invPos, hero.pos) <= 30 - (tries // 10)
			)

		-- directly trample grass
		if level.map[hero.pos] == Terrain.HIGH_GRASS or level.map[hero.pos] == Terrain.FURROWED_GRASS then
			level.map[hero.pos] = Terrain.GRASS
		end
		hero:resurrect()
		level:drop(Class.make(J.LostBackpack), invPos)
	end

	J.Notes.add(J.Notes.Landmark.LOST_PACK)

	Dungeon.switchLevel(level, hero.pos)
end

reset = function()
	local Dungeon = J.Dungeon
	J.Mob.holdAllies(Dungeon.level)

	J.SpecialRoom.resetPitRoom(Dungeon.depth + 1)

	local level = Dungeon.newLevel()
	Dungeon.switchLevel(level, level:entrance())
end

function InterlevelScene:onBackPressed()
	-- Do nothing
end

return InterlevelScene
