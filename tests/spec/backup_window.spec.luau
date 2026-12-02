-- WndAndroidLocalBackupRestore lays out as the original's: every line of
-- tests/fixtures/backup_window.txt, printed by tools/oracle/BackupWindowOracle.java from the
-- original run headless (text measured by its own FreeType), is rebuilt here by the same calls on
-- the port and compared word by word (numbers within 1e-3). Under four screens (360x640, 640x360,
-- 1280x720, 1920x1080), the window with no backup folder (every platform but Android, Roblox too:
-- the intro and the folder button) and with an Android folder URI (the folder's name, the backup
-- and restore buttons). The texts are the original's (Rebrand off, as in ui_rest.spec).
--
-- Not reached, here or in the oracle: what the buttons do (Android's folder picker and its files).
local fs = require("@lune/fs")
local L = require("../lib/load")
local UiDump = require("../lib/ui_dump")
local J = L.shared("J")
local Class = J.Class

local got: { string } = {}
local U = UiDump.new(J, got)
local p, dump = U.p, U.dump

local SCREENS = {
	{ 360, 640, 1, 0 },
	{ 640, 360, 1, 0 },
	{ 1280, 720, 1, 0 },
	{ 1920, 1080, 1, 0 },
}

local FOLDER = "content://com.android.externalstorage.documents/tree/primary%3AShattered%20Backups"

-- the scenes windows open on (WindowsAOracle.scenes): the PixelScene as Game.scene()
local function scenes(s: any)
	J.Game.instance = setmetatable({ _scene = s, requestedReset = false }, J.Game)
end

local function clear()
	J.PointerEvent.clearListeners()
	J.KeyEvent.clearListeners()
end

local function run()
	local Game, SPDSettings, PixelScene, FileUtils = J.Game, J.SPDSettings, J.PixelScene, J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	Game.versionCode = 932
	Game.realTime = 0
	local platform = Class.make(J.PlatformSupport)
	local folder: string? = nil
	function platform.getExternalDataFolder(_self: any, _name: string): string?
		return folder
	end
	Game.platform = platform
	J.KeyBindings.setAllBindings(J.SPDAction.getDefaults())
	J.Rebrand.ON = false
	for _, s in SCREENS do
		Game.width = s[1]
		Game.height = s[2]
		Game.density = s[3]
		SPDSettings.interfaceSize(s[4])
		SPDSettings.scale(0)
		clear()
		J.Dungeon.challenges = 0
		local sc = Class.make(PixelScene)
		sc:create()
		scenes(sc)
		p(table.concat({ "Z", s[1], s[2], s[3], s[4], PixelScene.defaultZoom, tostring(PixelScene.landscape()) }, " "))
		folder = nil
		local w = Class.make(J.WndAndroidLocalBackupRestore)
		dump("backup none", w)
		w:destroy()
		folder = FOLDER
		w = Class.make(J.WndAndroidLocalBackupRestore)
		dump("backup folder", w)
		w:destroy()
		clear()
	end
end

return {
	["the backup window lays out as the original"] = function()
		local ok, err = xpcall(run, debug.traceback)
		J.Rebrand.ON = true
		if not ok then
			error("the port's run failed after " .. #got .. " lines: " .. tostring(err), 0)
		end
		UiDump.compare(UiDump.lines(fs.readFile("tests/fixtures/backup_window.txt")), got)
	end,
}
