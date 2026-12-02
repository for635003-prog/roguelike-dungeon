-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/PointerEvent.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Presses, releases, cancels and hovers since the last frame, in the game's pixels, wait in a
-- queue that Game.update empties once a frame through a stack-mode Signal: the newest listener
-- (the top window's PointerArea) is asked first and a true answer stops the event. A pointer that
-- is down is kept by its id; a later event of that id updates it, and one of the same type (a
-- drag) is sent as nil, the drag tick every PointerArea holding that pointer turns into onDrag.
--
-- The one Java constructor overload with no button gives NONE. Game.platform may be absent (tests)
-- or lack setOnscreenKeyboardVisible (Roblox has no keyboard to hide); the call is then skipped.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local PointerEvent = Class.new("com.watabou.input.PointerEvent")

PointerEvent.Type = J.JEnum.new("com.watabou.input.PointerEvent$Type", {
	"DOWN",
	"UP",
	"CANCEL",
	"HOVER",
})
local Type = PointerEvent.Type

-- buttons (libGDX's Input.Buttons)
PointerEvent.NONE = -1
PointerEvent.LEFT = 0
PointerEvent.RIGHT = 1
PointerEvent.MIDDLE = 2
PointerEvent.BACK = 3 -- currently unused
PointerEvent.FORWARD = 4 -- currently unused

-- new PointerEvent(x, y, id, type) or new PointerEvent(x, y, id, type, button)
function PointerEvent:init(x: number, y: number, id: number, eventType: any, button: number?)
	if J.Cursor.isCursorCaptured() then
		-- the original's: y is half the width too
		x = J.Game.width // 2
		y = J.Game.width // 2
	end
	-- one point, shared until current is replaced
	local p = Class.make(J.PointF, x, y)
	self.start = p
	self.current = p
	self.id = id
	self.type = eventType
	-- for hover events, to ensure hover always ends even with overlapping elements
	self.handled = false
	self.button = if button == nil then PointerEvent.NONE else button
end

-- update(other) takes the other event's point; update(x, y) moves this one's
function PointerEvent:update(x: any, y: number?)
	if y == nil then
		self.current = x.current
		return
	end
	self.current:set(x, y)
end

function PointerEvent:up(): any
	if self.type == Type.DOWN then
		self.type = Type.UP
	end
	return self
end

function PointerEvent:cancel(): any
	if self.type == Type.DOWN then
		self.type = Type.CANCEL
	end
	return self
end

function PointerEvent:handle(): any
	self.handled = true
	return self
end

-- **********************
-- *** Static members ***
-- **********************

local pointerSignal: any

-- Accumulated pointer events
local pointerEvents: any
local activePointers: any

local lastHoverPos: any

function PointerEvent.__clinit()
	pointerSignal = Class.make(J.Signal, true)
	pointerEvents = Class.make(J.ArrayList)
	activePointers = Class.make(J.HashMap)
	lastHoverPos = Class.make(J.PointF)
end

function PointerEvent.addPointerListener(listener: any)
	pointerSignal:add(listener)
end

function PointerEvent.removePointerListener(listener: any)
	pointerSignal:remove(listener)
end

function PointerEvent.clearListeners()
	pointerSignal:removeAll()
end

function PointerEvent.currentHoverPos(): any
	if lastHoverPos.x == 0 and lastHoverPos.y == 0 then
		local Game = J.Game
		lastHoverPos.x = Game.width // 2
		lastHoverPos.y = Game.height // 2
	end
	return lastHoverPos:clone()
end

function PointerEvent.setHoverPos(pos: any)
	lastHoverPos:set(pos)
end

function PointerEvent.addPointerEvent(event: any)
	pointerEvents:add(event)
end

function PointerEvent.addIfExisting(event: any)
	if activePointers:containsKey(event.id) then
		pointerEvents:add(event)
	end
end

PointerEvent.clearKeyboardThisPress = true

local function hideKeyboard()
	local platform = J.Game.platform
	if platform ~= nil and platform.setOnscreenKeyboardVisible ~= nil then
		platform:setOnscreenKeyboardVisible(false, false)
	end
end

function PointerEvent.processPointerEvents()
	if pointerEvents:isEmpty() then
		return
	end

	-- handle any hover events separately first as we may need to add drag events
	local hovered = false
	for _, p in pointerEvents do
		if p.type == Type.HOVER then
			lastHoverPos:set(p.current)
			pointerSignal:dispatch(p)
			hovered = true
		end
	end

	for _, p in pointerEvents do
		if p.type == Type.HOVER then
			continue
		end
		PointerEvent.clearKeyboardThisPress = true
		if activePointers:containsKey(p.id) then
			local existing = activePointers:get(p.id)
			existing.current = p.current
			if existing.type == p.type then
				pointerSignal:dispatch(nil)
			elseif p.type == Type.DOWN then
				pointerSignal:dispatch(existing)
			elseif p.type == Type.UP then
				activePointers:remove(existing.id)
				pointerSignal:dispatch(existing:up())
			elseif p.type == Type.CANCEL then
				activePointers:remove(existing.id)
				pointerSignal:dispatch(existing:cancel())
			end
		else
			if p.type == Type.DOWN then
				activePointers:put(p.id, p)
			end
			pointerSignal:dispatch(p)
		end
		if PointerEvent.clearKeyboardThisPress then
			-- most press events should clear the keyboard
			hideKeyboard()
		end
	end
	pointerEvents:clear()

	-- add drag events for any emulated presses
	local ControllerHandler = J.ControllerHandler
	if hovered and activePointers:containsKey(ControllerHandler.CONTROLLER_POINTER_ID) then
		J.Game.inputHandler:emulateDrag(ControllerHandler.CONTROLLER_POINTER_ID)
	end
end

return PointerEvent
