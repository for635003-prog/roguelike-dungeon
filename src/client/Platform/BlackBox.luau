-- The screen's half of the black box (docs/DECISIONS.md A12; src/server/BlackBox.luau keeps the
-- record; tools/blackbox/README.md is the field reference). The game runs here, so this side says
-- what happens: the device once, the boot times, a stats row and the frame rate and memory once a
-- minute, events as they happen (BlackBoxTap watches the game for them), the Roblox menu, the
-- window's focus, the input in use, idling, script errors as <script>:<line>, and the moment of
-- leaving, sent again every 10 s and at once when the menu opens or the window loses focus (the
-- client sends nothing once it is gone). Only names go up: our own ids and the original's class
-- names, never typed text (the custom seed's text, any name).
--
-- Other client code logs its own events through BlackBox.event(kind, detail?, number?): a kind of
-- at most 20 characters and a detail of at most 40, letters, digits and . _ / - : only (the server
-- drops anything else). Events made before start() wait in a short queue.

local BlackBox = {}

local t0 = os.clock()
local remote: any = nil
local queue: { { any } } = {}
local boot: { [string]: number } = {}
local saved, slots = false, 0
local started = false

local function send(kind: string, a: any?, b: any?)
	if remote ~= nil then
		pcall(function()
			remote:FireServer(kind, a, b)
		end)
	elseif #queue < 100 then
		table.insert(queue, { kind, a, b })
	end
end

-- An event of any client code: BlackBox.event("prompt", "favourite", 1)
function BlackBox.event(kind: string, detail: string?, n: number?)
	send(kind, detail, n)
end

-- The player's files are in (init.client.luau, before the game reads or writes any): whether he has
-- played before (the settings file the game writes on its first run) and how many runs are saved.
function BlackBox.files(store: any)
	boot.files = os.clock() - t0
	pcall(function()
		saved = store:exists("settings.xml")
		for i = 1, 6 do
			if store:exists("game" .. i .. "/game.dat") then
				slots += 1
			end
		end
	end)
end

-- A boot step done ("lang": the game's language set up), in seconds since this script started
function BlackBox.mark(name: string)
	boot[name] = os.clock() - t0
end

-- Starts it once the game is made (init.client.luau, after app:create()). opts: { J }
function BlackBox.start(opts: any)
	if started then
		return
	end
	started = true
	boot.create = os.clock() - t0

	local GuiService = game:GetService("GuiService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local ScriptContext = game:GetService("ScriptContext")
	local Stats = game:GetService("Stats")
	local UserInputService = game:GetService("UserInputService")

	local J = opts.J
	local Format = J.BlackBoxFormat
	local Tap = require(script.Parent:WaitForChild("BlackBoxTap")) :: any
	local tap = Tap.new({ J = J, out = send })
	pcall(tap.install, tap)

	-- the server's remote; what was said before it came goes first
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		local r = if remotes then remotes:WaitForChild("BlackBox", 60) else nil
		if r == nil then
			return
		end
		remote = r
		local list = queue
		queue = {}
		for _, q in list do
			send(q[1], q[2], q[3])
		end
	end)

	-- the device and the boot, once a real screen size has come (it can read 1x1 for a moment)
	task.spawn(function()
		local cam = workspace.CurrentCamera
		local size = if cam then cam.ViewportSize else Vector2.new(1, 1)
		for _ = 1, 20 do
			if size.X > 2 and size.Y > 2 then
				break
			end
			task.wait(0.5)
			cam = workspace.CurrentCamera
			size = if cam then cam.ViewportSize else size
		end
		local touch, mouse = UserInputService.TouchEnabled, UserInputService.MouseEnabled
		local kb, pad, vr =
			UserInputService.KeyboardEnabled, UserInputService.GamepadEnabled, UserInputService.VREnabled
		local short = math.min(size.X, size.Y)
		local k = if vr
			then "vr"
			elseif GuiService:IsTenFootInterface() then "console"
			elseif touch and not mouse and not kb then (if short < 600 then "phone" else "tablet")
			else "pc"
		local lang = nil
		pcall(function()
			lang = J.Messages.lang():code()
		end)
		send("dev", {
			k = k,
			w = math.floor(size.X),
			h = math.floor(size.Y),
			touch = touch,
			mouse = mouse,
			kb = kb,
			pad = pad,
			vr = vr,
			lang = lang,
			saved = saved,
			slots = slots,
		})
		send("boot", { files = boot.files, lang = boot.lang, create = boot.create, el = os.clock() - t0 })
	end)

	-- the frame: the scene and the windows; frames counted for the rate
	local frames = 0
	RunService.RenderStepped:Connect(function()
		frames += 1
		pcall(tap.frame, tap)
	end)

	-- what he does with Roblox's own menu (where Leave is), the window and the input
	local lastInput = os.clock()
	local menu = false
	local focus = true
	local focusAt = 0
	local function leaveMoment()
		local ok, l = pcall(tap.leave, tap)
		if not ok then
			l = {}
		end
		l.still = math.floor(os.clock() - lastInput)
		l.menu = menu
		l.focus = focus
		l.focusFor = if focus then nil else math.floor(os.clock() - focusAt)
		send("last", l)
	end
	UserInputService.InputBegan:Connect(function()
		lastInput = os.clock()
	end)
	GuiService.MenuOpened:Connect(function()
		menu = true
		send("menu", "open")
		leaveMoment()
	end)
	GuiService.MenuClosed:Connect(function()
		menu = false
		send("menu", "close")
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		focus = false
		focusAt = os.clock()
		send("focus", "lost")
		leaveMoment()
	end)
	UserInputService.WindowFocused:Connect(function()
		focus = true
		send("focus", "back")
	end)
	-- the kind of input in use, only when it really changes (a phone flips between touch and mouse
	-- types all the time), at most 10 a visit
	local inputClass, inputSent = nil, 0
	UserInputService.LastInputTypeChanged:Connect(function(t: Enum.UserInputType)
		local c = if t == Enum.UserInputType.Touch
			then "touch"
			elseif string.find(t.Name, "Gamepad") then "pad"
			elseif t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse") then "mouse"
			else nil
		if c and c ~= inputClass and inputSent < 10 then
			inputClass = c
			inputSent += 1
			send("input", c)
		end
	end)
	-- Roblox's idle clock (from about two minutes without input), at most 40 a visit
	local afk = 0
	Players.LocalPlayer.Idled:Connect(function(secs: number)
		if afk < 40 then
			afk += 1
			send("afk", nil, math.floor(secs))
		end
	end)
	-- script errors that nothing caught, as <script>:<line> (the game's own, caught each frame, are
	-- reported through Game.reportException, BlackBoxTap), at most 10 a visit
	local errors = 0
	ScriptContext.Error:Connect(function(message: string, trace: string)
		if errors >= Format.MAX_ERRORS then
			return
		end
		local id = Format.errorId(message, Tap.SKIP) or Format.errorId(trace, Tap.SKIP)
		if id ~= nil then
			errors += 1
			send("cerr", id)
		end
	end)

	-- once a second the run; once a minute the stats row, the frame rate and memory; every 10 s the
	-- leave moment
	task.spawn(function()
		local since, second = os.clock(), 0
		task.wait(5)
		pcall(function()
			send("stats", tap:stats())
		end)
		while true do
			task.wait(1)
			second += 1
			pcall(tap.poll, tap)
			if second % 10 == 0 then
				leaveMoment()
			end
			if second % 60 == 0 then
				local c = os.clock()
				local fps = math.floor(frames / math.max(1, c - since) + 0.5)
				frames, since = 0, c
				send("perf", { fps = fps, mem = math.floor(Stats:GetTotalMemoryUsageMb()) })
				pcall(function()
					send("stats", tap:stats())
				end)
				if fps < 20 then
					send("lag", "fps", fps)
				end
			end
		end
	end)
end

return BlackBox
