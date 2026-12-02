-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/DeviceCompat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- libGDX's OS checks become questions to the platform object the client gives noosa's Game
-- (Game.platform): isAndroid(), isiOS(), isDesktop(), hasHardKeyboard(). Without a platform
-- (tests) it answers as the desktop build does.

local J = require(script.Parent.Parent.Parent.J)

local DeviceCompat = {}

local function ask(name: string, default: boolean): boolean
	local platform = J.Game.platform
	if platform ~= nil and platform[name] ~= nil then
		return platform[name](platform)
	end
	return default
end

-- return APi level on Android, major OS version on iOS, 0 on desktop
function DeviceCompat.getPlatformVersion(): number
	return 0
end

function DeviceCompat.isAndroid(): boolean
	return ask("isAndroid", false)
end

function DeviceCompat.isiOS(): boolean
	return ask("isiOS", false)
end

function DeviceCompat.isDesktop(): boolean
	return ask("isDesktop", true)
end

function DeviceCompat.hasHardKeyboard(): boolean
	return ask("hasHardKeyboard", DeviceCompat.isDesktop())
end

function DeviceCompat.isDebug(): boolean
	return string.find(J.Game.version, "INDEV", 1, true) ~= nil
end

-- Gdx.app.log prints "[tag] message"
function DeviceCompat.log(tag: string, message: string)
	print("[" .. tag .. "] " .. message)
end

-- the presenter draws in Roblox's GUI pixels, which are the game's pixels
function DeviceCompat.getRealPixelScaleX(): number
	return 1
end

function DeviceCompat.getRealPixelScaleY(): number
	return 1
end

return DeviceCompat
