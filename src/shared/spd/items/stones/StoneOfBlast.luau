-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfBlast.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfBlast = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfBlast", Runestone)

function StoneOfBlast:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_BLAST or 0
end

function StoneOfBlast:activate(cell: number)
	local ConjuredBomb = J.Bomb.ConjuredBomb
	Class.make(ConjuredBomb):explode(cell)
end

return StoneOfBlast
