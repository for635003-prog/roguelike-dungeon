-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoPlant.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local WndTitledMessage = J.WndTitledMessage
local WndInfoPlant = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoPlant", WndTitledMessage)

function WndInfoPlant:init(plant: any)
	WndTitledMessage.init(
		self,
		J.TerrainFeaturesTilemap.tile(plant.pos, J.Dungeon.level.map[plant.pos]),
		J.Messages.titleCase(plant:name()),
		plant:desc()
	)
end

return WndInfoPlant
