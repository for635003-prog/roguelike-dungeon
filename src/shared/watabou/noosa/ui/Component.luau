-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/ui/Component.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The base of every UI widget: a Group with a box. The constructor calls createChildren() before
-- a subclass's own fields are set, as Java's does (a subclass's init calls Component.init first,
-- then sets its fields). Java's fields `width`/`height` share their names with methods, so they
-- are `_width`/`_height` (docs/PORTING.md section 9); `x` and `y` keep their names.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Group = J.Group
local Component = Class.new("com.watabou.noosa.ui.Component", Group)

function Component:init()
	Group.init(self)
	self.x = 0
	self.y = 0
	self._width = 0
	self._height = 0
	self:createChildren()
end

function Component:setPos(x: number, y: number): any
	self.x = x
	self.y = y
	self:layout()

	return self
end

function Component:setSize(width: number, height: number): any
	self._width = width
	self._height = height
	self:layout()

	return self
end

function Component:setRect(x: number, y: number, width: number, height: number): any
	self.x = x
	self.y = y
	self._width = width
	self._height = height
	self:layout()

	return self
end

function Component:inside(x: number, y: number): boolean
	return x >= self.x and y >= self.y and x < self.x + self._width and y < self.y + self._height
end

function Component:fill(c: any)
	self:setRect(c.x, c.y, c._width, c._height)
end

function Component:left(): number
	return self.x
end

function Component:right(): number
	return self.x + self._width
end

function Component:centerX(): number
	return self.x + self._width / 2
end

function Component:top(): number
	return self.y
end

function Component:bottom(): number
	return self.y + self._height
end

function Component:centerY(): number
	return self.y + self._height / 2
end

function Component:width(): number
	return self._width
end

function Component:height(): number
	return self._height
end

function Component:createChildren() end

function Component:layout() end

return Component
