-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/SPDSettings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each setting's setter and getter are one function: SPDSettings.zoom(3) sets, SPDSettings.zoom()
-- reads. The statics of GameSettings (getInt, put, ...) are reached through the superclass.
--
-- Locale.getDefault() is the platform's locale (Game.platform:locale(), in Locale.toString() form,
-- "en" when there is no platform), which only matters while no language is chosen.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local GameSettings = J.GameSettings
local SPDSettings = Class.new("com.shatteredpixel.shatteredpixeldungeon.SPDSettings", GameSettings)

local getInt, getLong, getBoolean, getString, put =
	GameSettings.getInt, GameSettings.getLong, GameSettings.getBoolean, GameSettings.getString, GameSettings.put

local function setting(...: any): boolean
	return select("#", ...) > 0
end

--Version info

SPDSettings.KEY_VERSION = "version"

function SPDSettings.version(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_VERSION, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_VERSION, 0)
end

--Display

SPDSettings.KEY_FULLSCREEN = "fullscreen" --used to hide navbars on mobile
SPDSettings.KEY_LANDSCAPE = "force_landscape"
SPDSettings.KEY_ZOOM = "zoom"
SPDSettings.KEY_BRIGHTNESS = "brightness"
SPDSettings.KEY_GRID = "visual_grid"
SPDSettings.KEY_CAMERA_FOLLOW = "camera_follow"
SPDSettings.KEY_SCREEN_SHAKE = "screen_shake"

function SPDSettings.fullscreen(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_FULLSCREEN, (...))

		J.ShatteredPixelDungeon.updateSystemUI()
		return nil
	end
	return getBoolean(SPDSettings.KEY_FULLSCREEN, true)
end

function SPDSettings.landscape(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_LANDSCAPE, (...))
		J.ShatteredPixelDungeon.instance:updateDisplaySize()
		return nil
	end
	return getBoolean(SPDSettings.KEY_LANDSCAPE, false)
end

function SPDSettings.zoom(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_ZOOM, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_ZOOM, 0)
end

function SPDSettings.brightness(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_BRIGHTNESS, (...))
		J.GameScene.updateFog()
		return nil
	end
	return getInt(SPDSettings.KEY_BRIGHTNESS, 0, -2, 2)
end

function SPDSettings.visualGrid(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_GRID, (...))
		J.GameScene.updateMap()
		return nil
	end
	return getInt(SPDSettings.KEY_GRID, 0, -1, 2)
end

function SPDSettings.cameraFollow(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_CAMERA_FOLLOW, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_CAMERA_FOLLOW, 4, 1, 4)
end

function SPDSettings.screenShake(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_SCREEN_SHAKE, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_SCREEN_SHAKE, 2, 0, 4)
end

--Interface

SPDSettings.KEY_UI_SIZE = "full_ui"
SPDSettings.KEY_SCALE = "scale"
SPDSettings.KEY_QUICK_SWAP = "quickslot_swapper"
SPDSettings.KEY_FLIPTOOLBAR = "flipped_ui"
SPDSettings.KEY_FLIPTAGS = "flip_tags"
SPDSettings.KEY_BARMODE = "toolbar_mode"
SPDSettings.KEY_SLOTWATERSKIN = "quickslot_waterskin"
SPDSettings.KEY_SYSTEMFONT = "system_font"
SPDSettings.KEY_VIBRATION = "vibration"

SPDSettings.KEY_GAMES_SORT = "games_sort"

--0 = mobile, 1 = mixed (large without inventory in main UI), 2 = large
function SPDSettings.interfaceSize(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_UI_SIZE, (...))
		return nil
	end
	local Game = J.Game
	local size = getInt(SPDSettings.KEY_UI_SIZE, if J.DeviceCompat.isDesktop() then 2 else 0)
	if size > 0 then
		--force mobile UI if there is not enough space for full UI
		local PixelScene = J.PixelScene
		local f32 = J.Jm.f32
		-- MIN_WIDTH_FULL and MIN_HEIGHT_FULL are floats
		local wMin = f32(Game.width / PixelScene.MIN_WIDTH_FULL)
		local hMin = f32(Game.height / PixelScene.MIN_HEIGHT_FULL)
		if math.min(wMin, hMin) < f32(2 * Game.density) then
			size = 0
		end
	end
	return size
end

function SPDSettings.scale(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_SCALE, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_SCALE, 0)
end

function SPDSettings.quickSwapper(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_QUICK_SWAP, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_QUICK_SWAP, true)
end

function SPDSettings.flipToolbar(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_FLIPTOOLBAR, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_FLIPTOOLBAR, false)
end

function SPDSettings.flipTags(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_FLIPTAGS, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_FLIPTAGS, false)
end

function SPDSettings.toolbarMode(...: any): string?
	if setting(...) then
		put(SPDSettings.KEY_BARMODE, (...))
		return nil
	end
	return getString(SPDSettings.KEY_BARMODE, if J.PixelScene.landscape() then "GROUP" else "SPLIT")
end

function SPDSettings.quickslotWaterskin(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_SLOTWATERSKIN, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_SLOTWATERSKIN, true)
end

function SPDSettings.systemFont(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_SYSTEMFONT, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_SYSTEMFONT, J.Languages.requiresSmoothFont(SPDSettings.language()))
end

function SPDSettings.vibration(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_VIBRATION, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_VIBRATION, true)
end

function SPDSettings.gamesInProgressSort(...: any): string?
	if setting(...) then
		put(SPDSettings.KEY_GAMES_SORT, (...))
		return nil
	end
	return getString(SPDSettings.KEY_GAMES_SORT, "level")
end

--Game State

SPDSettings.KEY_LAST_CLASS = "last_class"
SPDSettings.KEY_CHALLENGES = "challenges"
SPDSettings.KEY_CUSTOM_SEED = "custom_seed"
SPDSettings.KEY_LAST_DAILY = "last_daily"
SPDSettings.KEY_INTRO = "intro"

SPDSettings.KEY_SUPPORT_NAGGED = "support_nagged"
SPDSettings.KEY_VICTORY_NAGGED = "victory_nagged"
SPDSettings.KEY_VAULT_INJURE_WARNS = "vault_injure_warns"

function SPDSettings.intro(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_INTRO, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_INTRO, true)
end

function SPDSettings.lastClass(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_LAST_CLASS, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_LAST_CLASS, 0, 0, 3)
end

function SPDSettings.challenges(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_CHALLENGES, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_CHALLENGES, 0, 0, J.Challenges.MAX_VALUE)
end

function SPDSettings.customSeed(...: any): string?
	if setting(...) then
		put(SPDSettings.KEY_CUSTOM_SEED, (...))
		return nil
	end
	return getString(SPDSettings.KEY_CUSTOM_SEED, "", 20)
end

function SPDSettings.lastDaily(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_LAST_DAILY, (...))
		return nil
	end
	return getLong(SPDSettings.KEY_LAST_DAILY, 0)
end

function SPDSettings.supportNagged(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_SUPPORT_NAGGED, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_SUPPORT_NAGGED, false)
end

function SPDSettings.victoryNagged(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_VICTORY_NAGGED, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_VICTORY_NAGGED, false)
end

function SPDSettings.vaultInjureWarns(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_VAULT_INJURE_WARNS, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_VAULT_INJURE_WARNS, 0)
end

--Input

SPDSettings.KEY_CONTROLLER_SENS = "controller_sens"
SPDSettings.KEY_MOVE_SENS = "move_sens"

function SPDSettings.controllerPointerSensitivity(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_CONTROLLER_SENS, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_CONTROLLER_SENS, 5, 1, 10)
end

function SPDSettings.movementHoldSensitivity(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_MOVE_SENS, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_MOVE_SENS, 3, 0, 4)
end

--Connectivity

SPDSettings.KEY_NEWS = "news"
SPDSettings.KEY_UPDATES = "updates"
SPDSettings.KEY_BETAS = "betas"
SPDSettings.KEY_WIFI = "wifi"

SPDSettings.KEY_NEWS_LAST_READ = "news_last_read"

SPDSettings.newsDefault = true

function SPDSettings.news(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_NEWS, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_NEWS, SPDSettings.newsDefault)
end

function SPDSettings.updates(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_UPDATES, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_UPDATES, true)
end

function SPDSettings.betas(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_BETAS, (...))
		return nil
	end
	local version = J.Game.version
	return getBoolean(
		SPDSettings.KEY_BETAS,
		string.find(version, "BETA", 1, true) ~= nil or string.find(version, "RC", 1, true) ~= nil
	)
end

function SPDSettings.WiFi(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_WIFI, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_WIFI, true)
end

function SPDSettings.newsLastRead(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_NEWS_LAST_READ, (...))
		return nil
	end
	return getLong(SPDSettings.KEY_NEWS_LAST_READ, 0)
end

--Audio

SPDSettings.KEY_MUSIC = "music"
SPDSettings.KEY_MUSIC_VOL = "music_vol"
SPDSettings.KEY_SOUND_FX = "soundfx"
SPDSettings.KEY_SFX_VOL = "sfx_vol"
SPDSettings.KEY_IGNORE_SILENT = "ignore_silent"
SPDSettings.KEY_MUSIC_BG = "music_bg"

function SPDSettings.music(...: any): boolean?
	if setting(...) then
		local value = ...
		J.Music.INSTANCE:enable(value)
		put(SPDSettings.KEY_MUSIC, value)
		return nil
	end
	return getBoolean(SPDSettings.KEY_MUSIC, true)
end

function SPDSettings.musicVol(...: any): number?
	if setting(...) then
		local value = ...
		J.Music.INSTANCE:volume(J.Jm.f32(value * value / 100))
		put(SPDSettings.KEY_MUSIC_VOL, value)
		return nil
	end
	return getInt(SPDSettings.KEY_MUSIC_VOL, 10, 0, 10)
end

function SPDSettings.soundFx(...: any): boolean?
	if setting(...) then
		local value = ...
		J.Sample.INSTANCE:enable(value)
		put(SPDSettings.KEY_SOUND_FX, value)
		return nil
	end
	return getBoolean(SPDSettings.KEY_SOUND_FX, true)
end

function SPDSettings.SFXVol(...: any): number?
	if setting(...) then
		local value = ...
		J.Sample.INSTANCE:volume(J.Jm.f32(value * value / 100))
		put(SPDSettings.KEY_SFX_VOL, value)
		return nil
	end
	return getInt(SPDSettings.KEY_SFX_VOL, 10, 0, 10)
end

function SPDSettings.ignoreSilentMode(...: any): boolean?
	if setting(...) then
		local value = ...
		put(SPDSettings.KEY_IGNORE_SILENT, value)
		J.Game.platform:setHonorSilentSwitch(not value)
		return nil
	end
	return getBoolean(SPDSettings.KEY_IGNORE_SILENT, false)
end

function SPDSettings.playMusicInBackground(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_MUSIC_BG, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_MUSIC_BG, true)
end

--Languages

SPDSettings.KEY_LANG = "language"

-- Locale.getDefault(), as its Locale.toString() form
local function defaultLocale(): string
	local platform = J.Game.platform
	if platform ~= nil and platform.locale ~= nil then
		return platform:locale()
	end
	return "en"
end

function SPDSettings.language(...: any): any
	local Languages = J.Languages
	if setting(...) then
		local lang = ...
		put(SPDSettings.KEY_LANG, lang:code())
		return nil
	end
	local code = getString(SPDSettings.KEY_LANG, nil)
	if code == nil then
		return Languages.matchLocale(defaultLocale())
	else
		return Languages.matchCode(code)
	end
end

--Window management (desktop only atm)

SPDSettings.KEY_WINDOW_WIDTH = "window_width"
SPDSettings.KEY_WINDOW_HEIGHT = "window_height"
SPDSettings.KEY_WINDOW_MAXIMIZED = "window_maximized"
SPDSettings.KEY_FULLSCREEN_MONITOR = "fullscreen_monitor"

function SPDSettings.windowResolution(...: any): any
	if setting(...) then
		local p = ...
		put(SPDSettings.KEY_WINDOW_WIDTH, p.x)
		put(SPDSettings.KEY_WINDOW_HEIGHT, p.y)
		return nil
	end
	local INT_MAX = J.Jm.INT_MAX
	return Class.make(
		J.Point,
		getInt(SPDSettings.KEY_WINDOW_WIDTH, 800, 720, INT_MAX),
		getInt(SPDSettings.KEY_WINDOW_HEIGHT, 600, 400, INT_MAX)
	)
end

function SPDSettings.windowMaximized(...: any): boolean?
	if setting(...) then
		put(SPDSettings.KEY_WINDOW_MAXIMIZED, (...))
		return nil
	end
	return getBoolean(SPDSettings.KEY_WINDOW_MAXIMIZED, false)
end

function SPDSettings.fulLScreenMonitor(...: any): number?
	if setting(...) then
		put(SPDSettings.KEY_FULLSCREEN_MONITOR, (...))
		return nil
	end
	return getInt(SPDSettings.KEY_FULLSCREEN_MONITOR, 0)
end

return SPDSettings
