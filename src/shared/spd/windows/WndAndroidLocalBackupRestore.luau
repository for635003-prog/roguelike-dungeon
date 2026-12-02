-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndAndroidLocalBackupRestore.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. WndSettings opens it on Android only, so on Roblox nothing does. The streams are
-- text (docs/PORTING.md section 9, Bundle.read and Bundle.write): Game.platform's
-- readExternalDataFile gives the file's text or nil, writeExternalDataFile an object with
-- write(text) and close(), or nil, where the original's would throw; a nil one fails as the
-- original's null stream does, inside the same try. The anonymous RedButtons and
-- WndHardNotifications are objects with their methods set on them; the try/catch (Exception)
-- blocks are pcalls.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Window = J.Window
local WndAndroidLocalBackupRestore =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndAndroidLocalBackupRestore", Window)

WndAndroidLocalBackupRestore.WIDTH_P = 120
WndAndroidLocalBackupRestore.WIDTH_L = 144

WndAndroidLocalBackupRestore.MARGIN = 2
WndAndroidLocalBackupRestore.BUTTON_HEIGHT = 18

-- the backup button's confirmation: writes the rankings, badges and journal into backup.dat
local function backupNow(backupFolder: string)
	local Game, Messages, FileUtils = J.Game, J.Messages, J.FileUtils
	local Rankings, Badges, Journal, Icons = J.Rankings, J.Badges, J.Journal, J.Icons
	local SPD = J.ShatteredPixelDungeon
	local thisCls = WndAndroidLocalBackupRestore
	local ok = pcall(function()
		local out = Game.platform:writeExternalDataFile(backupFolder, "backup.dat")
		Rankings.INSTANCE:load()
		Badges.loadGlobal()
		Journal.loadGlobal()

		local backup = Class.make(J.Bundle)
		if FileUtils.fileExists(Rankings.RANKINGS_FILE) then
			backup:put(Rankings.RANKINGS_FILE, FileUtils.bundleFromFile(Rankings.RANKINGS_FILE))
		end
		--no halls functionality in OSS but we check for the file anyway
		if FileUtils.fileExists("hall.dat") then
			backup:put("hall.dat", FileUtils.bundleFromFile("hall.dat"))
		end
		if FileUtils.fileExists(Badges.BADGES_FILE) then
			backup:put(Badges.BADGES_FILE, FileUtils.bundleFromFile(Badges.BADGES_FILE))
		end
		if FileUtils.fileExists(Journal.JOURNAL_FILE) then
			backup:put(Journal.JOURNAL_FILE, FileUtils.bundleFromFile(Journal.JOURNAL_FILE))
		end
		backup:put("version", Game.versionCode)
		-- Bundle.write(backup, out): a null stream throws here, as the original's does
		out:write(J.Bundle.write(backup))
		out:close()

		SPD.scene():addToFront(
			Class.make(
				J.WndTitledMessage,
				Icons.INFO:get(),
				Messages.get(thisCls, "title"),
				Messages.get(thisCls, "backup_success")
			)
		)
	end)
	if not ok then
		SPD.scene():addToFront(Class.make(J.WndError, Messages.get(thisCls, "backup_failed")))
	end
end

-- the restore button's confirmation: deletes the games in progress and puts the backup's files back
local function restoreNow(backup: any)
	local Messages, FileUtils = J.Messages, J.FileUtils
	local Rankings, Badges, Journal, Icons = J.Rankings, J.Badges, J.Journal, J.Icons
	local GamesInProgress, Dungeon = J.GamesInProgress, J.Dungeon
	local SPD = J.ShatteredPixelDungeon
	local thisCls = WndAndroidLocalBackupRestore
	local failures = ""

	for i = 0, GamesInProgress.MAX_SLOTS - 1 do
		if GamesInProgress.gameExists(i) then
			Dungeon.deleteGame(i, true)
		end
	end

	if
		not pcall(function()
			Rankings.INSTANCE:unload()
			if backup:contains(Rankings.RANKINGS_FILE) then
				FileUtils.bundleToFile(Rankings.RANKINGS_FILE, backup:getBundle(Rankings.RANKINGS_FILE))
			else
				FileUtils.deleteFile(Rankings.RANKINGS_FILE)
			end
			Rankings.INSTANCE:load()
		end)
	then
		failures ..= " " .. Messages.get(J.RankingsScene, "title")
	end

	pcall(function()
		if backup:contains("hall.dat") then
			FileUtils.bundleToFile("hall.dat", backup:getBundle("hall.dat"))
		else
			FileUtils.deleteFile("hall.dat")
		end
	end)

	if
		not pcall(function()
			Badges.unload()
			if backup:contains(Badges.BADGES_FILE) then
				FileUtils.bundleToFile(Badges.BADGES_FILE, backup:getBundle(Badges.BADGES_FILE))
			else
				FileUtils.deleteFile(Badges.BADGES_FILE)
			end
			Badges.loadGlobal()
		end)
	then
		failures ..= " " .. Messages.get(J.WndJournal.BadgesTab, "title")
	end

	if
		not pcall(function()
			Journal.unload()
			if backup:contains(Journal.JOURNAL_FILE) then
				FileUtils.bundleToFile(Journal.JOURNAL_FILE, backup:getBundle(Journal.JOURNAL_FILE))
			else
				FileUtils.deleteFile(Journal.JOURNAL_FILE)
			end
			Journal.loadGlobal()
		end)
	then
		failures ..= Messages.get(J.JournalScene, "title")
	end

	local finalFailures = failures
	SPD.switchScene(J.TitleScene, {
		beforeCreate = function(_cb: any) end,
		afterCreate = function(_cb: any)
			if finalFailures == "" then
				SPD.scene():addToFront(
					Class.make(
						J.WndTitledMessage,
						Icons.INFO:get(),
						Messages.get(thisCls, "title"),
						Messages.get(thisCls, "restore_success")
					)
				)
			else
				SPD.scene():addToFront(Class.make(J.WndError, Messages.get(thisCls, "restore_fail" .. finalFailures)))
			end
		end,
	})
end

function WndAndroidLocalBackupRestore:init()
	Window.init(self)
	local Game, Messages, PixelScene = J.Game, J.Messages, J.PixelScene
	local Rankings, Badges, Journal, Icons = J.Rankings, J.Badges, J.Journal, J.Icons
	local RedButton = J.RedButton
	local SPD = J.ShatteredPixelDungeon
	local MARGIN, BUTTON_HEIGHT = WndAndroidLocalBackupRestore.MARGIN, WndAndroidLocalBackupRestore.BUTTON_HEIGHT

	Rankings.INSTANCE:load()
	Badges.loadGlobal()
	Journal.loadGlobal()

	local width = if PixelScene.landscape()
		then WndAndroidLocalBackupRestore.WIDTH_L
		else WndAndroidLocalBackupRestore.WIDTH_P

	local tfTitle = Class.make(J.IconTitle, Icons.DATA:get(), Messages.get(self, "title"))
	tfTitle:setRect(0, 0, width, 0)
	self:add(tfTitle)

	local pos = tfTitle:bottom() + 2 * MARGIN

	--shorthand variable, used a lot of messages
	local thisCls = WndAndroidLocalBackupRestore

	local backupFolder = Game.platform:getExternalDataFolder("")

	if backupFolder == nil then
		local tfMesage = PixelScene.renderTextBlock(6)
		tfMesage:text(Messages.get(self, "intro_body"), width)
		tfMesage:setPos(0, pos)
		self:add(tfMesage)

		pos = tfMesage:bottom() + 2 * MARGIN

		local wnd = self
		local btnCreateFolder = Class.make(RedButton, Messages.get(self, "assign_folder"))
		function btnCreateFolder.onClick(_b: any)
			Game.platform:createExternalDataFolder("Shattered Backups", function(foldername: string?)
				SPD.runOnRenderThread(function()
					if foldername ~= nil then
						wnd:hide()
						SPD.scene():addToFront(Class.make(WndAndroidLocalBackupRestore))
					end
				end)
			end)
		end
		btnCreateFolder:setRect(0, pos, width, BUTTON_HEIGHT)
		self:add(btnCreateFolder)

		pos += BUTTON_HEIGHT
	else
		local folderName = backupFolder
		--have to trim excess from the URI
		local at = string.find(folderName, "%3A", 1, true)
		-- indexOf gives -1 when it is not there, so substring(-1 + 3) drops two characters
		folderName = string.sub(folderName, (if at ~= nil then at - 1 else -1) + 3 + 1)
		folderName = string.gsub(folderName, "%%20", " ")

		local message = Messages.get(self, "main_body", folderName)

		local tfMesage = PixelScene.renderTextBlock(6)
		tfMesage:text(message, width)
		tfMesage:setPos(0, pos)
		self:add(tfMesage)

		pos = tfMesage:bottom() + 2 * MARGIN

		local btnBackup = Class.make(RedButton, Messages.get(self, "backup"))
		function btnBackup.onClick(_b: any)
			local wnd = Class.make(
				J.WndHardNotification,
				Icons.INFO:get(),
				Messages.get(thisCls, "title"),
				Messages.get(thisCls, "backup_confirm_body"),
				Messages.get(thisCls, "backup"),
				3
			)
			function wnd.buttonPressed(_w: any)
				backupNow(backupFolder)
			end
			function wnd.onBackPressed(w: any)
				w:hide() --always possible to back out
			end
			SPD.scene():addToFront(wnd)
		end
		btnBackup:setRect(0, pos, width, BUTTON_HEIGHT)
		self:add(btnBackup)

		pos += BUTTON_HEIGHT + MARGIN

		local btnRestore = Class.make(RedButton, Messages.get(self, "restore"))
		function btnRestore.onClick(_b: any)
			local ok = pcall(function()
				local input = Game.platform:readExternalDataFile(backupFolder, "backup.dat")
				if input == nil then
					error("RuntimeException", 0)
				end
				local backup = J.Bundle.read(input)
				local backupVer = backup:getInt("version")
				local old = backupVer < SPD.v3_1_1

				local wnd = Class.make(
					J.WndHardNotification,
					Icons.WARNING:get(),
					Messages.get(thisCls, "title"),
					Messages.get(thisCls, "restore_confirm_body"),
					Messages.get(thisCls, "restore")
						.. (if old then "\n\n" .. Messages.get(thisCls, "restore_confirm_body_old") else ""),
					3
				)
				function wnd.buttonPressed(_w: any)
					restoreNow(backup)
				end
				function wnd.onBackPressed(w: any)
					w:hide() --always possible to back out
				end
				SPD.scene():addToFront(wnd)
			end)
			if not ok then
				SPD.scene():addToFront(Class.make(J.WndError, Messages.get(thisCls, "restore_file_error")))
			end
		end
		btnRestore:setRect(0, pos, width, BUTTON_HEIGHT)
		self:add(btnRestore)

		pos += BUTTON_HEIGHT
	end

	self:resize(width, J.Jm.toInt(pos))
end

return WndAndroidLocalBackupRestore
