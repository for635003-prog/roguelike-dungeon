-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/Signal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The backbone of input routing. A listener is a function (an anonymous Signal.Listener) or an
-- object with onSignal (a class that implements Signal.Listener); either returns true when it has
-- handled the signal. In stack mode the newest listener hears first. dispatch walks a snapshot of
-- the listeners and skips any that were removed while it ran, so a window that closes on a tap
-- stops hearing it at once, and one that opens hears only the next.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Signal = Class.new("com.watabou.utils.Signal")

Signal.Listener = Class.interface("com.watabou.utils.Signal$Listener")

-- Signal() and Signal(boolean stackMode)
function Signal:init(stackMode: boolean?)
	self.listeners = Class.make(J.LinkedList)

	self.stackMode = stackMode == true
end

function Signal:add(listener: any)
	if not self.listeners:contains(listener) then
		if self.stackMode then
			self.listeners:addFirst(listener)
		else
			self.listeners:addLast(listener)
		end
	end
end

function Signal:remove(listener: any)
	self.listeners:remove(listener)
end

function Signal:removeAll()
	self.listeners:clear()
end

function Signal:replace(listener: any)
	self:removeAll()
	self:add(listener)
end

function Signal:numListeners(): number
	return self.listeners:size()
end

-- listener.onSignal(t), for both kinds of listener
local function onSignal(listener: any, t: any): any
	if type(listener) == "function" then
		return listener(t)
	end
	return listener:onSignal(t)
end

function Signal:dispatch(t: any)
	local list = self.listeners:toArray()

	for _, listener in list do
		if self.listeners:contains(listener) then
			if onSignal(listener, t) then
				return
			end
		end
	end
end

return Signal
