-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/ui/Cursor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. libGDX's Gdx.input is the platform's `input` (Game.platform.input,
-- src/client/Platform/Input.luau on Roblox), as ControllerHandler reaches it, and is skipped when
-- there is none (tests): nothing is caught and the delta is (0, 0). Capturing the cursor is the
-- RadialMenu's: while captured, the mouse's movement turns the menu and the controller pointer
-- stays put.
--
-- setCustomCursor's image work (the type's PNG scaled by the zoom with nearest-neighbour filtering
-- into a power-of-two canvas, hotspot 0,0, then Gdx.graphics.newCursor and setCursor) is the
-- platform's: `Game.platform.graphics:newCursor(file, zoom)` returns the cursor (an object with
-- dispose()) and `setCursor(cursor)` shows it. No platform has graphics yet: Roblox's Mouse.Icon
-- takes only an uploaded image, so the system cursor stays (docs/PORTING.md section 9).
-- Checked against the compiled original by tests/spec/cursor.spec.luau
-- (tools/oracle/CursorOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Cursor = {}

local function platform(): any
	return J.Game.platform
end

-- Gdx.input
local function gdxInput(): any
	local p = platform()
	return if p ~= nil then p.input else nil
end

-- Gdx.graphics
local function gdxGraphics(): any
	local p = platform()
	return if p ~= nil then p.graphics else nil
end

local currentCursor: any = nil

--TODO if we ever add more cursors, should cache their pixmaps rather than always remaking
Cursor.Type = J.JEnum.new("com.watabou.noosa.ui.Cursor$Type", {
	{ "DEFAULT", "gdx/cursor_mouse.png" },
	{ "CONTROLLER", "gdx/cursor_controller.png" },
}, function(self: any, file: string)
	self.file = file
end)

local lastType: any = nil
local lastZoom = 0

function Cursor.setCustomCursor(type: any, zoom: number)
	--custom cursors (i.e. images which replace the mouse icon) are only supported on desktop
	if not J.DeviceCompat.isDesktop() then
		return
	end

	if currentCursor ~= nil then
		if lastType == type and lastZoom == zoom then
			return
		end

		currentCursor:dispose()
		currentCursor = nil
	end

	-- the platform builds the image (see the header); with no graphics the system cursor stays
	local graphics = gdxGraphics()
	if graphics == nil then
		return
	end

	currentCursor = graphics:newCursor(type.file, zoom)
	graphics:setCursor(currentCursor)

	lastType = type
	lastZoom = zoom
end

local cursorCaptured = false

function Cursor.captureCursor(captured: boolean)
	cursorCaptured = captured

	local input = gdxInput()
	if captured then
		if input ~= nil then
			input:setCursorCatched(true)
		end
	else
		local ControllerHandler = J.ControllerHandler
		if ControllerHandler.controllerPointerActive() then
			ControllerHandler.setControllerPointer(true)
			local Game = J.Game
			ControllerHandler.updateControllerPointer(
				Class.make(J.PointF, f32(Game.width / f32(2)), f32(Game.height / f32(2))),
				false
			)
		elseif input ~= nil then
			input:setCursorCatched(false)
		end
	end
end

function Cursor.getCursorDelta(): any
	local input = gdxInput()
	if input == nil then
		return Class.make(J.PointF, 0, 0)
	end
	return Class.make(J.PointF, input:getDeltaX(), input:getDeltaY())
end

function Cursor.isCursorCaptured(): boolean
	return cursorCaptured
end

return Cursor
