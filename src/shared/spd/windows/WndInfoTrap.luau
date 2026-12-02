-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local WndTitledMessage = J.WndTitledMessage
local WndInfoTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoTrap", WndTitledMessage)

function WndInfoTrap:init(trap: any)
	WndTitledMessage.init(
		self,
		J.TerrainFeaturesTilemap.tile(trap.pos, J.Dungeon.level.map[trap.pos]),
		J.Messages.titleCase(trap:name()),
		trap:desc()
	)
end

return WndInfoTrap
