-- When the game saves on Roblox (issue #144; docs/DECISIONS.md A8). The original saves the run on
-- the level transitions and when its launcher pauses the app (Game.pause -> GameScene.onPause ->
-- Dungeon.saveAll): Android pauses it when it goes to the background, the desktop backend when the
-- window is minimised or closed. Roblox has no such call, and a player leaves by the menu's Leave
-- button or by closing the tab, so this gives the game the same pause from Roblox's signals, plus a
-- periodic one for what gives no signal at all:
--
-- - pause(reason) / resume(reason): "focus" (UserInputService.WindowFocusReleased/WindowFocused: a
--   phone sending the app to the background, a player switching away) and "menu"
--   (GuiService.MenuOpened/MenuClosed: the menu holds the Leave button). The first reason pauses
--   the game once (Game:pause(), the scene's onPause: GameScene saves), the last one resumes it.
-- - A pause that comes while the hero is in the middle of a turn waits for the turn to end, at most
--   GRACE seconds (the original's waitForActorThread(500) in GameScene.onPause), then pauses anyway
--   as the original does when that wait runs out. A pause in InterlevelScene runs at once: its
--   onPause is Scene's, which saves nothing (InterlevelScene saves on its own).
-- - step() once a frame, after Game:render: the waiting pause, and the autosave: GameScene.onPause
--   called every AUTOSAVE seconds while a run is played, only when the hero has waited for orders
--   for IDLE seconds with no actor in the middle of acting, and only when game time passed since
--   the last save. A save the
--   game makes itself counts: entering a floor (Dungeon.switchLevel saves there, as in the original,
--   so a new run is saved as soon as floor 1 is entered), InterlevelScene, items that save.
--
-- What is saved is sent to the server by the client's push after the frame (SaveStore). Runs in
-- Lune: the app, the clock and J's classes are given to new().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local J: any = require(if typeof(Shared) == "Instance" then Shared:WaitForChild("J") else Shared.J)
local Class = J.Class

local Lifecycle = {}
Lifecycle.__index = Lifecycle

-- seconds between autosaves (docs/DECISIONS.md A8 has the measured cost of a save)
Lifecycle.AUTOSAVE = 30
-- seconds a pause waits for the hero's turn to end (the original's 500 ms)
Lifecycle.GRACE = 0.5
-- seconds the hero has waited for orders before an autosave: a save takes a frame or more (A8), so
-- it is not made between the steps of a walk or the taps of a fight, only when the player stops
Lifecycle.IDLE = 0.25

-- new({ app, saves?, clock?, autosave?, grace?, idle? }): app is the Game (ShatteredPixelDungeon);
-- saves() counts the game.dat files written (SaveStore.gameSaves), so the game's own saves count
function Lifecycle.new(opts: any): any
	local self = setmetatable({}, Lifecycle)
	self.app = opts.app
	self.clock = opts.clock or os.clock
	self.autosave = opts.autosave or Lifecycle.AUTOSAVE
	self.grace = opts.grace or Lifecycle.GRACE
	self.idle = opts.idle or Lifecycle.IDLE
	-- since when the hero has waited for orders (nil while a turn is played)
	self.readySince = nil :: number?
	-- the reasons the game is paused for, and when a pause still waiting for the turn was asked
	self.reasons = {} :: { [string]: boolean }
	self.pending = nil :: number?
	self.paused = false
	-- how many game.dat saves the store has seen (countSaves()), when the run was last saved and
	-- the game time it was saved at
	self.countSaves = opts.saves or function(): number
		return 0
	end
	self.seenSaves = self.countSaves()
	self.savedAt = self.clock()
	self.savedMark = nil :: string?
	-- what the saves cost: count, total and longest in milliseconds
	self.saves = 0
	self.totalMs = 0
	self.maxMs = 0
	return self
end

local function gameScene(): any
	local scene = J.Game.scene()
	if scene ~= nil and J.has("GameScene") and Class.isA(scene, J.GameScene) and J.GameScene.scene == scene then
		return scene
	end
	return nil
end

-- the game time: Actor.fixTime moves time from the actors' clocks into Statistics.duration, so
-- their sum only grows when a turn is played; with the floor it marks a state that was saved
local function mark(): string
	local Dungeon = J.Dungeon
	return string.format("%d/%d/%.3f", Dungeon.depth, Dungeon.branch, J.Statistics.duration + J.Actor.now())
end

-- Whether a pause would save a state the original saves between turns: always outside GameScene;
-- in it, when the hero waits for orders (hero.ready) and the actor thread waits for the scene, not
-- for a sprite, with no scene change on the way.
function Lifecycle:betweenTurns(): boolean
	local Game = J.Game
	if Game.instance == nil or Game.switchingScene() then
		return false
	end
	local scene = Game.scene()
	if scene == nil or not (J.has("GameScene") and Class.isA(scene, J.GameScene)) then
		return true
	end
	if gameScene() == nil then
		return false
	end
	local hero = J.Dungeon.hero
	if hero == nil or not hero:isAlive() or not hero._ready then
		return false
	end
	local thread = J.GameScene.actorThread()
	if thread ~= nil and J.Actor.threadAlive(thread) and J.Actor.waitingFor ~= "notify" then
		return false
	end
	return true
end

-- a save, timed; one that fails (the error goes on to the client's report) is tried again only
-- after the next interval, not every frame
local function timed(self: any, fn: () -> ())
	self.savedAt = self.clock()
	local t0 = os.clock()
	fn()
	local ms = (os.clock() - t0) * 1000
	self.saves += 1
	self.totalMs += ms
	self.maxMs = math.max(self.maxMs, ms)
	self.seenSaves = self.countSaves()
	if gameScene() ~= nil and J.Dungeon.hero ~= nil then
		self.savedMark = mark()
	end
end

-- the pause itself: Game:pause(), once per pause
function Lifecycle:doPause()
	self.pending = nil
	self.paused = true
	timed(self, function()
		self.app:pause()
	end)
end

function Lifecycle:pause(reason: string)
	if self.reasons[reason] then
		return
	end
	local first = next(self.reasons) == nil
	self.reasons[reason] = true
	if not first or self.paused or self.pending ~= nil then
		return
	end
	if self:betweenTurns() then
		self:doPause()
	else
		self.pending = self.clock()
	end
end

function Lifecycle:resume(reason: string)
	if not self.reasons[reason] then
		return
	end
	self.reasons[reason] = nil
	if next(self.reasons) ~= nil then
		return
	end
	if self.pending ~= nil then
		-- back before the turn ended: the pause never happened, the autosave goes on as before
		self.pending = nil
		return
	end
	if self.paused then
		self.paused = false
		self.app:resume()
	end
end

-- Once a frame, after the game's.
function Lifecycle:step()
	local now = self.clock()
	if self.pending ~= nil then
		if self:betweenTurns() or now - self.pending >= self.grace then
			self:doPause()
		end
		return
	end
	local saves = self.countSaves()
	if saves ~= self.seenSaves then
		-- the game saved itself (a floor entered, InterlevelScene, an item that saves)
		self.seenSaves = saves
		self.savedAt = now
		self.savedMark = if gameScene() ~= nil and J.Dungeon.hero ~= nil then mark() else nil
		return
	end
	local scene = gameScene()
	if scene ~= nil and self:betweenTurns() then
		self.readySince = self.readySince or now
	else
		self.readySince = nil
	end
	if self.paused or now - self.savedAt < self.autosave or scene == nil then
		return
	end
	if self.readySince == nil or now - self.readySince < self.idle or mark() == self.savedMark then
		return
	end
	timed(self, function()
		scene:onPause()
	end)
end

return Lifecycle
