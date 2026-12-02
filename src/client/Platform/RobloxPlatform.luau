-- The platform the original asks Game.platform for, on Roblox (issue #111): what desktop's
-- DesktopPlatformSupport and Android's AndroidPlatformSupport do for the original, answered with
-- Roblox's services. A subclass of the ported PlatformSupport (src/shared/watabou/utils), which
-- keeps the fonts (baked) and the text splitter.
--
-- - Gdx.input and Gdx.audio: `input` (Input.luau) and `audio` (Audio.luau).
-- - Density: libGDX's getDensity() is the screen's dpi / 160. A touch screen's GUI pixels are
--   points, which is what Android's density turns into pixels, so it is 1; a desktop's GUI pixels
--   are the monitor's, which libGDX's desktop backend reports as ~96 dpi, 0.6.
-- - The device kind: a screen with touch and no keyboard plays as the original's mobile builds
--   (isDesktop false: mobile interface size, soft keyboard); anything else as desktop. Never
--   Android or iOS: what the original does only there (backups, the iOS mp3s) does not apply.
-- - Orientation: the landscape setting asks for a landscape screen on phones
--   (PlayerGui.ScreenOrientation), as Android's updateDisplaySize does; full screen is Roblox's,
--   so supportsFullScreen is false and updateSystemUI does nothing.
-- - Safe insets: the device's safe area (a probe ScreenGui with DeviceSafeInsets) and Roblox's top bar
--   (GuiService.TopbarInset, inside that area), which the game is drawn under.
-- - Haptics: none (no vibration), links: not opened (a log line), the quit button: nothing, as
--   on the web build.
-- - The locale (Locale.getDefault(), which picks the language on a first run): the player's Roblox
--   locale (Player.LocaleId) as Android would report it (src/shared/Platform/Locale).
-- - The on-screen keyboard and text entry: a TextBox over the game (TextField.luau); the
--   clipboard is in memory (Roblox gives a game no clipboard access).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared: any = ReplicatedStorage:WaitForChild("Shared")
local J: any = require(Shared:WaitForChild("J"))
local Class = J.Class

local TextField = require(script.Parent:WaitForChild("TextField"))
local Locale = require(Shared:WaitForChild("Platform"):WaitForChild("Locale")) :: any

local PlatformSupport = J.PlatformSupport
local RobloxPlatform = Class.new("roguelike.platform.RobloxPlatformSupport", PlatformSupport)

-- new RobloxPlatform({ root, player, playerGui, input, audio, uis, guiService, log })
function RobloxPlatform:init(opts: any)
	PlatformSupport.init(self)
	self.root = opts.root
	self.player = opts.player
	self.playerGui = opts.playerGui
	self.input = opts.input
	self.audio = opts.audio
	self.uis = opts.uis
	self.guiService = opts.guiService
	self.log = opts.log or print
	self.fields = {}
	local clip = { contents = nil :: string? }
	function clip.hasContents(c: any): boolean
		return c.contents ~= nil and c.contents ~= ""
	end
	function clip.getContents(c: any): string?
		return c.contents
	end
	function clip.setContents(c: any, s: string?)
		c.contents = s
	end
	self.clipboard = clip
end

function RobloxPlatform:touchOnly(): boolean
	local uis = self.uis
	return uis.TouchEnabled and not uis.KeyboardEnabled
end

function RobloxPlatform:density(): number
	return if self:touchOnly() then 1 else 0.6
end

function RobloxPlatform:isDesktop(): boolean
	return not self:touchOnly()
end

function RobloxPlatform:isAndroid(): boolean
	return false
end

function RobloxPlatform:isiOS(): boolean
	return false
end

function RobloxPlatform:hasHardKeyboard(): boolean
	return self.uis.KeyboardEnabled
end

function RobloxPlatform:locale(): string
	local player = self.player
	return Locale.fromRoblox(if player ~= nil then player.LocaleId else nil)
end

function RobloxPlatform:updateDisplaySize()
	if not self:touchOnly() or self.playerGui == nil then
		return
	end
	local landscape = J.SPDSettings.landscape()
	self.playerGui.ScreenOrientation = if landscape
		then Enum.ScreenOrientation.LandscapeSensor
		else Enum.ScreenOrientation.Sensor
end

function RobloxPlatform:updateSystemUI() end

function RobloxPlatform:supportsFullScreen(): boolean
	return false
end

-- A full-screen frame in a ScreenGui with the device's safe insets: where it sits against our own
-- full-screen root gives the notch, the rounded corners and the home bar, in the root's pixels.
function RobloxPlatform:safeProbe(): Frame?
	if self.probe ~= nil then
		return self.probe
	end
	if self.playerGui == nil or self.root == nil then
		return nil
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "SafeAreaProbe"
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Name = "Probe"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = sg
	sg.Parent = self.playerGui
	self.probe = f
	return f
end

-- the device's safe insets (left, top, right, bottom) against our root
function RobloxPlatform:deviceInsets(): (number, number, number, number)
	local probe, root = self:safeProbe(), self.root
	if probe == nil or root == nil then
		return 0, 0, 0, 0
	end
	local p, s = probe.AbsolutePosition, probe.AbsoluteSize
	local rp, rs = root.AbsolutePosition, root.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then
		return 0, 0, 0, 0
	end
	return math.max(0, p.X - rp.X),
		math.max(0, p.Y - rp.Y),
		math.max(0, (rp.X + rs.X) - (p.X + s.X)),
		math.max(0, (rp.Y + rs.Y) - (p.Y + s.Y))
end

-- INSET_BLK, what blocks drawing and touch: the device's safe area (notch, home bar). INSET_ALL and
-- INSET_LRG also keep clear of Roblox's own buttons along the top: GuiService.TopbarInset is
-- measured inside the device's safe area, so its bottom is moved down by the device's top inset (on
-- the owner's phone, 2026-12-02, the hero's health was under Roblox's buttons and the hero list was
-- cut by the bottom edge while these were zero).
function RobloxPlatform:getSafeInsets(level: number): any
	local l, t, r, b = self:deviceInsets()
	local gs = self.guiService
	if level ~= PlatformSupport.INSET_BLK and gs ~= nil then
		local band = gs.TopbarInset
		local top = if band.Max.Y > 0 then t + band.Max.Y else t
		local topLeft = gs:GetGuiInset()
		t = math.max(top, topLeft.Y)
	end
	return Class.make(J.RectF, l, t, r, b)
end

function RobloxPlatform:supportsVibration(): boolean
	return false
end

function RobloxPlatform:vibrate(_millis: number) end

function RobloxPlatform:openURI(uri: string): boolean
	self.log("[platform] links do not open on Roblox: " .. tostring(uri))
	return false
end

function RobloxPlatform:newTextField(multiline: boolean, size: number): any
	local field = TextField.new(self.root, multiline, size)
	field.platform = self
	table.insert(self.fields, field)
	local dispose = field.dispose
	field.dispose = function(f: any)
		local i = table.find(self.fields, f)
		if i then
			table.remove(self.fields, i)
		end
		dispose(f)
	end
	return field
end

-- the soft keyboard comes with a focused TextBox; hiding it releases the focus
function RobloxPlatform:setOnscreenKeyboardVisible(visible: boolean, _multiline: boolean)
	if not visible then
		for _, f in self.fields do
			f:release()
		end
	end
end

-- Game.finish(): the quit button does nothing on Roblox, as on the web
function RobloxPlatform:exit()
	self.log("[platform] quit: leave the game from Roblox's menu")
end

return RobloxPlatform
