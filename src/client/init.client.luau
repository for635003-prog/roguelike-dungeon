-- The client: runs the game (docs/DECISIONS.md A1) on the noosa port, drawn by the presenter (A3).
-- It does what the original's DesktopLauncher and libGDX's backend do (issue #111): it sets the
-- version, the settings and the file store (here the player's files, loaded from the server and
-- kept in memory, SaveStore), makes ShatteredPixelDungeon with the Roblox platform, then calls
-- create(), resize() whenever the screen changes and render(dt) every frame. The game picks its
-- first scene as the original does (WelcomeScene, which goes on to TitleScene).
--
-- Changed files go to the server after each frame, from a thread of their own. The game is paused
-- as Android's backend pauses it when the window loses focus (a phone sending the app to the
-- background, a player switching away) and when the Roblox menu opens (its Leave button), and
-- GameScene saves then; while a run is played it also saves every half minute between turns, for
-- a closed tab or a crash, which give no signal (Platform/Lifecycle; docs/DECISIONS.md A8).
--
-- The game's text is the original's, in the language the player chose (issue #143): English is
-- here, any other language is fetched from the server (MessageLoader) before the game starts, so
-- the first scene is already in it. Roblox's automatic translation is off for the game's GUI
-- (AutoLocalize false on its ScreenGui, which its descendants follow): it would rewrite the
-- original's text word by word, without its context, over the original's own translations.
--
-- A revive for Robux is offered when the hero dies (Platform/RobuxRevive, src/shared/Revive).
--
-- The black box (Platform/BlackBox, BlackBoxTap; docs/DECISIONS.md A12) watches the game from the
-- outside and reports each visit to the server: it changes nothing the game does.
--
-- The noosa test scene (Dev/NoosaDemo) runs instead when Workspace has the attribute NoosaDemo
-- set to true.

local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local J = require(Shared:WaitForChild("J")) :: any
local Class = J.Class

local Platform = script:WaitForChild("Platform")
local Presenter = require(Platform:WaitForChild("Presenter"))
-- the black box (Platform/BlackBox; docs/DECISIONS.md A12), required first so its boot times count
-- from here
local BlackBox = require(Platform:WaitForChild("BlackBox")) :: any

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
local gui = Instance.new("ScreenGui")
gui.Name = "Game"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.ResetOnSpawn = false
gui.AutoLocalize = false
gui.Parent = playerGui
local root = Presenter.mount(gui)
root.AutoLocalize = false

local Game = J.Game
local Input = require(Platform:WaitForChild("Input")) :: any

-- the smooth font's widths (Gfx/Fonts): Roblox's own text, measured as the presenter shows it
J.Fonts.measureText = function(text: string, size: number): number
	return Presenter.measureText(TextService, text, size)
end

local function startDemo()
	local Demo = require(script.Dev:WaitForChild("NoosaDemo"))(J)
	local platform = {
		density = function()
			return 1
		end,
		input = Input.new(root),
	}
	return Class.make(Game, Demo, platform), nil
end

local function startGame()
	local SaveStore = require(Platform:WaitForChild("SaveStore")) :: any
	local Preferences = require(Platform:WaitForChild("Preferences")) :: any
	local Audio = require(Platform:WaitForChild("Audio")) :: any
	local RobloxPlatform = require(Platform:WaitForChild("RobloxPlatform")) :: any

	-- the version players see is this game's own; the version code stays the original's, which its
	-- compatibility code reads (src/shared/Rebrand; docs/PORTING.md section 9)
	Game.version = J.Rebrand.VERSION
	Game.versionCode = 932

	-- the player's files, from the server
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	local saveFiles = if remotes then remotes:WaitForChild("SaveFiles", 30) :: RemoteFunction? else nil
	local remote = nil
	if saveFiles ~= nil then
		remote = function(request: any): any
			return (saveFiles :: RemoteFunction):InvokeServer(request)
		end
	end
	local store = SaveStore.new(remote, function(line: string)
		warn(line)
	end)
	store:load()
	BlackBox.files(store)
	J.FileUtils.setDefaultFileProperties(store, "")
	J.GameSettings.set(Preferences.new(store))

	local platform = Class.make(RobloxPlatform, {
		root = root,
		player = Players.LocalPlayer,
		playerGui = playerGui,
		input = Input.new(root),
		audio = Audio.new(SoundService),
		uis = UserInputService,
		guiService = GuiService,
		log = print,
	})
	local app = Class.make(J.ShatteredPixelDungeon, platform)

	-- languages from the server (Messages is first touched here, with the settings and the
	-- platform's locale in place)
	local messages = if remotes then remotes:WaitForChild("Messages", 30) :: RemoteFunction? else nil
	local MessageLoader = require(Platform:WaitForChild("MessageLoader")) :: any
	local loader = MessageLoader.new(function(request: any): any
		if messages == nil then
			error("no Messages remote")
		end
		return (messages :: RemoteFunction):InvokeServer(request)
	end, J.Messages, print)
	J.Messages.loader = function(l: any, done: (boolean) -> ())
		loader:load(l, done, Game.runOnRenderThread)
	end

	-- the language the game starts in (the saved choice, or the player's Roblox locale on a first
	-- run), fetched now when it is not English, so that Messages is set up with its text
	local lang = J.SPDSettings.language()
	if not J.Messages.available(lang) then
		loader:fetch(lang)
	end
	J.Messages.setup(lang)
	BlackBox.mark("lang")

	-- the revive for Robux (src/shared/Revive; docs/DECISIONS.md D9): prices read from Roblox, never
	-- written in the game, so managed pricing can set them
	local revive = if remotes then remotes:WaitForChild("Revive", 30) :: RemoteFunction? else nil
	if revive ~= nil then
		local RobuxRevive = require(Platform:WaitForChild("RobuxRevive")) :: any
		local robux = RobuxRevive.new({
			market = game:GetService("MarketplaceService"),
			player = Players.LocalPlayer,
			infoType = Enum.InfoType.Product,
			invoke = function(request: any): any
				return (revive :: RemoteFunction):InvokeServer(request)
			end,
			defer = Game.runOnRenderThread,
			spawn = task.spawn,
			wait = task.wait,
			products = require(Shared:WaitForChild("Products")),
			log = warn,
		})
		robux:prefetch()
		J.Revive.platform = robux
	end

	-- the heroes sold as game passes (src/shared/HeroPasses; docs/DECISIONS.md D10): ownership and
	-- prices read from Roblox, never written in the game
	if remotes then
		local HeroPassStore = require(Platform:WaitForChild("HeroPassStore")) :: any
		local passes = HeroPassStore.new({
			market = game:GetService("MarketplaceService"),
			player = Players.LocalPlayer,
			infoType = Enum.InfoType.GamePass,
			defer = Game.runOnRenderThread,
			spawn = task.spawn,
			wait = task.wait,
			passes = J.HeroPasses,
			log = warn,
		})
		passes:prefetch()
		J.HeroPasses.platform = passes
	end

	-- Studio only: commands for screenshots and checks (Dev/ShotHook; nothing on a live server)
	require(script:WaitForChild("Dev"):WaitForChild("ShotHook")).start(J)

	-- Roblox's favourite and notification prompts in the first minutes (Platform/SocialPrompts;
	-- docs/DECISIONS.md D11)
	if remotes then
		local SocialPrompts = require(Platform:WaitForChild("SocialPrompts")) :: any
		local prompts = SocialPrompts.new({
			aes = game:GetService("AvatarEditorService"),
			ens = game:GetService("ExperienceNotificationService"),
			placeId = game.PlaceId,
			itemType = Enum.AvatarItemType.Asset,
			settings = J.GameSettings,
			state = function(): any
				local scene = J.Game.scene()
				local hero = J.Dungeon.hero
				local window = false
				if scene ~= nil and scene.members ~= nil then
					for i = 0, scene.members:size() - 1 do
						local g = scene.members:get(i)
						if g ~= nil and g.alive and Class.isA(g, J.Window) then
							window = true
							break
						end
					end
				end
				return {
					scene = if scene == nil then "" else Class.simpleName(Class.of(scene) :: any),
					depth = J.Dungeon.depth or 0,
					alive = hero ~= nil and hero:isAlive(),
					window = window,
					menu = GuiService.MenuIsOpen,
				}
			end,
			spawn = task.spawn,
			event = BlackBox.event,
			log = warn,
		})
		task.spawn(function()
			while true do
				task.wait(2)
				local ok, err = pcall(prompts.tick, prompts, 2)
				if not ok then
					warn("[prompts] " .. tostring(err))
				end
			end
		end)
	end
	return app, store
end

local app, store
if workspace:GetAttribute("NoosaDemo") == true then
	app, store = startDemo()
else
	app, store = startGame()
end

Game.present = function(list, count)
	Presenter.present(list, count, Game.width, Game.height)
end
app:create()

local function resize()
	local size = root.AbsoluteSize
	app:resize(math.floor(size.X), math.floor(size.Y))
end

-- The safe insets (the device's safe area and Roblox's top bar) can settle or move after the scene
-- was made, without the screen's size changing: the scene is made again with them, as a resize does.
do
	local platform = J.Game.platform
	local last = ""
	local function insetsKey(): string
		if platform == nil or platform.getSafeInsets == nil then
			return ""
		end
		local r = platform:getSafeInsets(J.PlatformSupport.INSET_ALL)
		local b = platform:getSafeInsets(J.PlatformSupport.INSET_BLK)
		return string.format("%d %d %d %d %d", r.left, r.top, r.right, r.bottom, b.bottom)
	end
	local function insetsMoved()
		local key = insetsKey()
		if key == last then
			return
		end
		local first = last == ""
		last = key
		if not first and J.Game.scene() ~= nil and J.ShatteredPixelDungeon.seamlessResetScene ~= nil then
			J.ShatteredPixelDungeon.seamlessResetScene()
		end
	end
	last = insetsKey()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(insetsMoved)
	local probe = platform ~= nil and platform.safeProbe ~= nil and platform:safeProbe() or nil
	if probe ~= nil then
		probe:GetPropertyChangedSignal("AbsolutePosition"):Connect(insetsMoved)
		probe:GetPropertyChangedSignal("AbsoluteSize"):Connect(insetsMoved)
	end
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

-- the black box watches the game from here on (not in the noosa demo)
if store ~= nil then
	BlackBox.start({ J = J })
end

local function push()
	if store ~= nil and store:isDirty() and not store.pushing then
		task.spawn(store.push, store)
	end
end

-- Game.reportException (it prints the stack), and the game goes on with the next frame
local function report(err: any): any
	Game.reportException(err)
	return err
end

-- the pauses and the autosave (Platform/Lifecycle; docs/DECISIONS.md A8)
local Lifecycle = require(Platform:WaitForChild("Lifecycle")) :: any
local lifecycle = Lifecycle.new({
	app = app,
	saves = function(): number
		return if store ~= nil then store.gameSaves else 0
	end,
})

RunService.RenderStepped:Connect(function(dt)
	xpcall(app.render, report, app, dt)
	xpcall(lifecycle.step, report, lifecycle)
	push()
end)

local function paused(reason: string)
	xpcall(lifecycle.pause, report, lifecycle, reason)
	push()
end
local function resumed(reason: string)
	xpcall(lifecycle.resume, report, lifecycle, reason)
end
UserInputService.WindowFocusReleased:Connect(function()
	paused("focus")
end)
UserInputService.WindowFocused:Connect(function()
	resumed("focus")
end)
GuiService.MenuOpened:Connect(function()
	paused("menu")
end)
GuiService.MenuClosed:Connect(function()
	resumed("menu")
end)
