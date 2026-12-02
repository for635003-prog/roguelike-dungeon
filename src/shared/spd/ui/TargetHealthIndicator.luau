-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/TargetHealthIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `target` shares its name with the method target(), so the field is `_target`
-- (docs/PORTING.md section 9); target(ch) and target() are one method.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local HealthBar = J.HealthBar
local TargetHealthIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.TargetHealthIndicator", HealthBar)

TargetHealthIndicator.instance = nil :: any

function TargetHealthIndicator:init()
	self._target = nil
	HealthBar.init(self)

	TargetHealthIndicator.instance = self
end

function TargetHealthIndicator:update()
	HealthBar.update(self)

	local target = self._target
	if target ~= nil and target:isAlive() and target:isActive() and target.sprite ~= nil and target.sprite.visible then
		local sprite = target.sprite
		self._width = sprite:width()
		self.x = sprite.x
		self.y = sprite.y - 3
		self:level(target)
		self.visible = true
	else
		self.visible = false
	end
end

-- target(Char ch) sets it; target() reads it
function TargetHealthIndicator:target(...: any): any
	if select("#", ...) == 0 then
		return self._target
	end
	local ch = ...
	if ch ~= nil and ch:isAlive() and ch:isActive() then
		self._target = ch
	else
		self._target = nil
	end
	return nil
end

return TargetHealthIndicator
