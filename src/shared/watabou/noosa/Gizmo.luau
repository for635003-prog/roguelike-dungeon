-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Gizmo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Gizmo = Class.new("com.watabou.noosa.Gizmo")

function Gizmo:init()
	self.exists = true
	self.alive = true
	self.active = true
	self.visible = true
	self.parent = nil
	-- Java's field `camera` (see camera() below)
	self._camera = nil
end

function Gizmo:destroy()
	self.parent = nil
end

function Gizmo:update() end

function Gizmo:draw() end

function Gizmo:kill()
	self.alive = false
	self.exists = false
end

-- Not exactly opposite to "kill" method
function Gizmo:revive()
	self.alive = true
	self.exists = true
end

-- camera(). Java's field `camera` shares its name with this method, so the field is `_camera`
-- (docs/PORTING.md section 9). Like the original, the first call caches the parent's camera.
function Gizmo:camera(): any
	if self._camera ~= nil then
		return self._camera
	elseif self.parent ~= nil then
		local c = self.parent:camera()
		self._camera = c
		return c
	end
	return nil
end

function Gizmo:isVisible(): boolean
	if self.parent == nil then
		return self.visible
	end
	return self.visible and self.parent:isVisible()
end

function Gizmo:isActive(): boolean
	if self.parent == nil then
		return self.active
	end
	return self.active and self.parent:isActive()
end

function Gizmo:killAndErase()
	self:kill()
	if self.parent ~= nil then
		self.parent:erase(self)
	end
end

function Gizmo:remove()
	if self.parent ~= nil then
		self.parent:remove(self)
	end
end

return Gizmo
