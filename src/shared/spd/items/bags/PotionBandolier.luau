-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bags/PotionBandolier.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bag = J.Bag
local PotionBandolier = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bags.PotionBandolier", Bag)

function PotionBandolier:init()
	Bag.init(self)
	self._image = J.ItemSpriteSheet.BANDOLIER or 0
end

function PotionBandolier:canHold(item: any): boolean
	if Class.isA(item, J.Potion) or Class.isA(item, J.LiquidMetal) or Class.isA(item, J.Waterskin) then
		return Bag.canHold(self, item)
	else
		return false
	end
end

function PotionBandolier:capacity(): number
	return 19
end

function PotionBandolier:value(): number
	return 40
end

return PotionBandolier
