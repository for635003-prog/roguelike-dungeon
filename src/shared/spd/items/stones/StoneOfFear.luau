-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfFear.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfFear = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfFear", Runestone)

function StoneOfFear:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_FEAR or 0
end

function StoneOfFear:activate(cell: number)
	local ch = J.Actor.findChar(cell)

	if ch ~= nil and ch.alignment ~= J.Char.Alignment.ALLY then
		local Terror = J.Terror
		J.Buff.affect(ch, Terror, Terror.DURATION).object = J.Item.curUser:id()
	end

	Class.make(J.Flare, 5, 16)
		:color(0xFF0000, true)
		:show(J.Dungeon.hero.sprite.parent, J.DungeonTilemap.tileCenterToWorld(cell), 2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
end

return StoneOfFear
