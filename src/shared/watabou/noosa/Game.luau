-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Game.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `scene` shares its name with the static scene(), so the field is `_scene`; the
-- instance's switchScene() is switchScene_() beside the static switchScene(c) (docs/PORTING.md
-- section 9).
--
-- The platform (src/client) plays libGDX's part: it calls create(), resize(w, h) when the screen
-- changes, and render(dt) every frame, and sets Game.present to the function that shows the
-- frame's draw list. Without a platform (tests) a frame is drawn into the list and nothing else.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Game = Class.new("com.watabou.noosa.Game")

Game.instance = nil :: any

-- Size of the drawing surface in device pixels
Game.width = 0
Game.height = 0

-- Density: mdpi=1, hdpi=1.5, xhdpi=2...
Game.density = 1

Game.version = ""
Game.versionCode = 0

Game.timeScale = 1
Game.elapsed = 0
Game.timeTotal = 0
Game.realTime = 0

Game.inputHandler = nil :: any
Game.platform = nil :: any

-- (list, count) -> (): shows a frame's draw list; set by the platform
Game.present = nil :: any

-- protected static: the scene class to switch to (ShatteredPixelDungeon reads it)
Game.sceneClass = nil :: any
local pending: { () -> () } = {}

-- TimeUtils.millis() is System.currentTimeMillis(): the wall clock in milliseconds since 1970,
-- which the daily run, the rankings' dates and the saves' "last played" read from realTime.
-- os.time() counts whole seconds; os.clock() adds the milliseconds since this module loaded.
local clockBase = os.time() * 1000 - os.clock() * 1000
local function millis(): number
	return math.floor(clockBase + os.clock() * 1000)
end

-- new Game(sceneClass, platform)
function Game:init(c: any, platform: any)
	Game.sceneClass = c
	Game.instance = self
	Game.platform = platform
	self._scene = nil
	self.requestedScene = nil
	self.requestedReset = true
	self.onChange = nil
	self.dt = 0
end

function Game:create()
	if Game.platform ~= nil and Game.platform.density ~= nil then
		Game.density = Game.platform:density()
	end
	Game.inputHandler = Class.make(J.InputHandler)
	J.Blending.useDefault()
	J.TextureCache.reload()
end

function Game:resize(width: number, height: number)
	if width == 0 or height == 0 then
		return
	end
	if height ~= Game.height or width ~= Game.width then
		Game.width = width
		Game.height = height
		Game.resetScene()
	end
end

-- render(dt): one frame, as libGDX calls it. dt is the time since the last frame in seconds.
function Game:render(dt: number)
	-- prevents weird rare cases where the app is running twice
	if Game.instance ~= self then
		self:finish()
		return
	end

	-- Gdx.app.postRunnable callbacks run before the frame
	if #pending > 0 then
		local run = pending
		pending = {}
		for _, fn in run do
			fn()
		end
	end

	self.dt = dt
	local NoosaScript = J.NoosaScript
	NoosaScript.beginFrame()
	NoosaScript.resetCamera()

	self:draw()

	if Game.present then
		Game.present(NoosaScript.list, NoosaScript.count)
	end

	self:step()
end

function Game:pause()
	if self._scene ~= nil then
		self._scene:onPause()
	end
end

function Game:resume() end

function Game:finish()
	if Game.platform ~= nil and Game.platform.exit then
		Game.platform:exit()
	end
end

function Game:destroy()
	if self._scene ~= nil then
		self._scene:destroy()
		self._scene = nil
	end
	Game.sceneClass = nil
	J.Music.INSTANCE:reset()
	J.Sample.INSTANCE:reset()
end

function Game:dispose()
	self:destroy()
end

function Game.resetScene()
	Game.switchScene(Game.sceneClass)
end

-- switchScene(c) or switchScene(c, callback) with callback.beforeCreate()/afterCreate()
function Game.switchScene(c: any, callback: any?)
	Game.sceneClass = c
	Game.instance.requestedReset = true
	Game.instance.onChange = callback
end

function Game.scene(): any
	return Game.instance._scene
end

function Game.switchingScene(): boolean
	return Game.instance.requestedReset
end

function Game:step()
	if self.requestedReset then
		self.requestedReset = false
		self.requestedScene = if Game.sceneClass then Class.make(Game.sceneClass) else nil
		if self.requestedScene ~= nil then
			self:switchScene_()
		end
	end
	self:update()
end

function Game:draw()
	if self._scene ~= nil then
		self._scene:draw()
	end
end

-- the instance's switchScene() (Java overloads the static one with it)
function Game:switchScene_()
	J.Camera.reset()
	if self._scene ~= nil then
		self._scene:destroy()
	end
	self._scene = self.requestedScene
	if self.onChange ~= nil then
		self.onChange:beforeCreate()
	end
	self._scene:create()
	if self.onChange ~= nil then
		self.onChange:afterCreate()
	end
	self.onChange = nil
	Game.elapsed = 0
	Game.timeScale = 1
	Game.timeTotal = 0
end

function Game:update()
	-- game will not process more than 200ms of graphics time per frame
	local f32 = J.Jm.f32
	local frameDelta = f32(math.min(0.2, self.dt))
	-- float32, as Java's: noosa's motion and timers add it up
	Game.elapsed = f32(Game.timeScale * frameDelta)
	Game.timeTotal = f32(Game.timeTotal + Game.elapsed)

	Game.realTime = millis()

	if Game.inputHandler ~= nil then
		Game.inputHandler:processAllEvents()
	end
	J.Music.INSTANCE:update()
	J.Sample.INSTANCE:update()
	if self._scene ~= nil then
		self._scene:update()
	end
	J.Camera.updateAll()
end

function Game.reportException(tr: any)
	warn("GAME", tostring(tr), debug.traceback())
end

function Game.runOnRenderThread(c: () -> ())
	table.insert(pending, c)
end

function Game.vibrate(milliseconds: number)
	local platform = Game.platform
	if platform ~= nil and platform.supportsVibration and platform:supportsVibration() then
		platform:vibrate(milliseconds)
	end
end

return Game
