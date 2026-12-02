-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Senior.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/city_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Monk = J.Monk
local Senior = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Senior", Monk)

function Senior:init()
	Monk.init(self)
	self.spriteClass = J.SeniorSprite

	self.loot = J.Pasty
	self._lootChance = 1
end

function Senior:move(step: number, travelling: boolean?)
	-- on top of the existing move bonus, senior monks get a further 1.66 cooldown reduction
	-- for a total of 3.33, double the normal 1.67 for regular monks
	if travelling then
		self.focusCooldown = f32(self.focusCooldown - f32(1.66))
	end
	Monk.move(self, step, travelling)
end

function Senior:damageRoll(): number
	return J.Random.NormalIntRange(16, 25)
end

return Senior
