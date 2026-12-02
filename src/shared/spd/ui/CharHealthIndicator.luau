-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/CharHealthIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `target` shares its name with the method target(), so the field is `_target`
-- (docs/PORTING.md section 9); target(ch) and target() are one method.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local HealthBar = J.HealthBar
local CharHealthIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.CharHealthIndicator", HealthBar)

local HEIGHT = 1

function CharHealthIndicator:init(c: any)
	HealthBar.init(self)
	self._target = c
	J.GameScene.add(self)
end

function CharHealthIndicator:createChildren()
	HealthBar.createChildren(self)
	self._height = HEIGHT
end

function CharHealthIndicator:update()
	HealthBar.update(self)

	local target = self._target
	if target ~= nil and target:isAlive() and target:isActive() and target.sprite.visible then
		local sprite = target.sprite
		self._width = f32(sprite:width() * f32(4 / 6))
		self.x = f32(sprite.x + f32(sprite:width() / 6))
		self.y = sprite.y - 2
		self:level(target)
		self.visible = target.HP < target.HT or target:shielding() > 0 or target:incomingDOT() > 0
	else
		self.visible = false
	end
end

-- target(Char ch) sets it; target() reads it
function CharHealthIndicator:target(...: any): any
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

return CharHealthIndicator
