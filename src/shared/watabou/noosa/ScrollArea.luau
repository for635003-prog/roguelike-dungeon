-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/ScrollArea.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous Signal.Listener of the field scrollListener is a function (docs/PORTING.md
-- section 3), made where Java's field initializer runs: after PointerArea's constructor.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local PointerArea = J.PointerArea

-- pointer area with additional support for detecting scrolling events
local ScrollArea = Class.new("com.watabou.noosa.ScrollArea", PointerArea)

-- new ScrollArea(Visual target) or new ScrollArea(x, y, width, height)
function ScrollArea:init(x: any, y: number?, width: number?, height: number?)
	PointerArea.init(self, x, y, width, height)

	self.scrollListener = function(event: any): boolean
		local Jm = J.Jm
		local hit = event ~= nil and self.target:overlapsScreenPoint(Jm.toInt(event.pos.x), Jm.toInt(event.pos.y))

		if not self:isActive() then
			return hit and self.blockLevel == PointerArea.ALWAYS_BLOCK
		end

		if hit then
			self:onScroll(event)
			return true
		end
		return false
	end

	J.ScrollEvent.addScrollListener(self.scrollListener)
end

function ScrollArea:onScroll(_event: any) end

function ScrollArea:destroy()
	PointerArea.destroy(self)
	J.ScrollEvent.removeScrollListener(self.scrollListener)
end

return ScrollArea
