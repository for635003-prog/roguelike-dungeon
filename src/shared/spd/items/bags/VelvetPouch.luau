-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bags/VelvetPouch.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bag = J.Bag
local VelvetPouch = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bags.VelvetPouch", Bag)

function VelvetPouch:init()
	Bag.init(self)
	self._image = J.ItemSpriteSheet.POUCH or 0
end

function VelvetPouch:canHold(item: any): boolean
	if
		Class.isA(item, J.Plant.Seed)
		or Class.isA(item, J.Runestone)
		or Class.isA(item, J.GooBlob)
		or Class.isA(item, J.MetalShard)
	then
		return Bag.canHold(self, item)
	else
		return false
	end
end

function VelvetPouch:capacity(): number
	return 19
end

function VelvetPouch:value(): number
	return 30
end

return VelvetPouch
