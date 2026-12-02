-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/PointerArea.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An input hotspot: a listener on PointerEvent's stack-mode signal, so the newest area is asked
-- first, hit-tested through its target's camera. blockLevel says whether a hit stops the event from
-- reaching older areas. Every button, window blocker and the cell selector is one.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Visual = J.Visual
local PointerArea = Class.new("com.watabou.noosa.PointerArea", Visual)
Class.implements(PointerArea, J.Signal.Listener)

PointerArea.ALWAYS_BLOCK = 0 -- Always block input to overlapping elements
PointerArea.BLOCK_WHEN_ACTIVE = 1 -- Only block when active (default)
PointerArea.NEVER_BLOCK = 2 -- Never block (handy for buttons in scroll areas)

-- new PointerArea(Visual target) or new PointerArea(x, y, width, height)
function PointerArea:init(x: any, y: number?, width: number?, height: number?)
	if type(x) == "number" then
		Visual.init(self, x, y, width, height)
	else
		Visual.init(self, 0, 0, 0, 0)
	end

	-- Its target can be pointerarea itself
	self.target = nil

	self.curEvent = nil
	self.hovered = false

	self.blockLevel = PointerArea.BLOCK_WHEN_ACTIVE

	if type(x) == "number" then
		self.target = self

		self.visible = false
	else
		self.target = x
	end

	J.PointerEvent.addPointerListener(self)
end

function PointerArea:onSignal(event: any): boolean
	local Type = J.PointerEvent.Type
	local Jm = J.Jm

	local hit = event ~= nil and self.target:overlapsScreenPoint(Jm.toInt(event.current.x), Jm.toInt(event.current.y))

	if not self:isActive() then
		return hit and self.blockLevel == PointerArea.ALWAYS_BLOCK
	end

	if hit then
		local returnValue = (event.type == Type.DOWN or event == self.curEvent)

		if event.type == Type.DOWN then
			if self.curEvent == nil then
				self.curEvent = event
			end
			self:onPointerDown(event)
		elseif event.type == Type.UP then
			self:onPointerUp(event)

			if self.curEvent == event then
				self.curEvent = nil
				self:onClick(event)
			end

		-- similar to up, but no click
		elseif event.type == Type.CANCEL then
			self:onPointerUp(event)

			if self.curEvent == event then
				self.curEvent = nil
			end
		elseif event.type == Type.HOVER then
			if event.handled and self.hovered then
				self.hovered = false
				self:onHoverEnd(event)
			elseif not event.handled and not self.hovered then
				self.hovered = true
				self:onHoverStart(event)
			end
			event:handle()
		end

		return returnValue and self.blockLevel ~= PointerArea.NEVER_BLOCK
	else
		if event == nil and self.curEvent ~= nil then
			self:onDrag(self.curEvent)
		elseif self.curEvent ~= nil and (event.type == Type.UP or event.type == Type.CANCEL) then
			self:onPointerUp(event)
			self.curEvent = nil
		elseif event ~= nil and event.type == Type.HOVER and self.hovered then
			self.hovered = false
			self:onHoverEnd(event)
		end

		return false
	end
end

function PointerArea:onPointerDown(_event: any) end

function PointerArea:onPointerUp(_event: any) end

function PointerArea:onClick(_event: any) end

function PointerArea:onDrag(_event: any) end

function PointerArea:onHoverStart(_event: any) end

function PointerArea:onHoverEnd(_event: any) end

function PointerArea:reset()
	self.curEvent = nil
end

-- moves this pointer area to the front of the pointer event order
function PointerArea:givePointerPriority()
	local PointerEvent = J.PointerEvent
	PointerEvent.removePointerListener(self)
	PointerEvent.addPointerListener(self)
end

function PointerArea:destroy()
	J.PointerEvent.removePointerListener(self)
	Visual.destroy(self)
end

return PointerArea
