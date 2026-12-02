-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/TenguDartTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local PoisonDartTrap = J.PoisonDartTrap
local TenguDartTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.TenguDartTrap", PoisonDartTrap)

function TenguDartTrap:init()
	PoisonDartTrap.init(self)
	self.canBeHidden = true
	self.canBeSearched = false
end

function TenguDartTrap:poisonAmount(): number
	if J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
		return 16 --51 damage total, equal to poison dart traps on floor 10
	else
		return 9 --18 damage total
	end
end

function TenguDartTrap:canTarget(ch: any): boolean
	return not Class.isA(ch, J.Tengu)
end

return TenguDartTrap
