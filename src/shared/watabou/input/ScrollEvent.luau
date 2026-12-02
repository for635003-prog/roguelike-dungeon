-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/ScrollEvent.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Mouse-wheel turns since the last frame, dispatched once a frame through a stack-mode Signal.
-- amount is libGDX's: positive when the wheel turns towards the player.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ScrollEvent = Class.new("com.watabou.input.ScrollEvent")

-- new ScrollEvent(mousePos, amount)
function ScrollEvent:init(mousePos: any, amount: number)
	self.amount = amount
	self.pos = mousePos
end

-- **********************
-- *** Static members ***
-- **********************

local scrollSignal: any

-- Accumulated key events
local scrollEvents: any

function ScrollEvent.__clinit()
	scrollSignal = Class.make(J.Signal, true)
	scrollEvents = Class.make(J.ArrayList)
end

function ScrollEvent.addScrollListener(listener: any)
	scrollSignal:add(listener)
end

function ScrollEvent.removeScrollListener(listener: any)
	scrollSignal:remove(listener)
end

function ScrollEvent.clearListeners()
	scrollSignal:removeAll()
end

function ScrollEvent.addScrollEvent(event: any)
	scrollEvents:add(event)
end

function ScrollEvent.processScrollEvents()
	if scrollEvents:isEmpty() then
		return
	end

	for _, k in scrollEvents do
		scrollSignal:dispatch(k)
	end
	scrollEvents:clear()
end

return ScrollEvent
