-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/WarpingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TeleportationTrap = J.TeleportationTrap
local WarpingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.WarpingTrap", TeleportationTrap)

function WarpingTrap:init()
	TeleportationTrap.init(self)
	local Trap = J.Trap
	self.color = Trap.TEAL
	self.shape = Trap.STARS
end

function WarpingTrap:activate()
	local Dungeon = J.Dungeon
	local BArray = J.BArray

	if Dungeon.level:distance(Dungeon.hero.pos, self.pos) <= 1 then
		BArray.setFalse(Dungeon.level.visited)
		BArray.setFalse(Dungeon.level.mapped)
	end

	TeleportationTrap.activate(self)

	J.GameScene.updateFog() --just in case hero wasn't moved
	Dungeon.observe()
end

return WarpingTrap
