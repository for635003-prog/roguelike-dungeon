-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bags/ScrollHolder.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bag = J.Bag
local ScrollHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bags.ScrollHolder", Bag)

function ScrollHolder:init()
	Bag.init(self)
	self._image = J.ItemSpriteSheet.HOLDER or 0
end

function ScrollHolder:canHold(item: any): boolean
	if
		Class.isA(item, J.Scroll)
		or Class.isA(item, J.Spell)
		or Class.isA(item, J.ArcaneResin)
		or Class.isA(item, J.Stylus)
	then
		return Bag.canHold(self, item)
	else
		return false
	end
end

function ScrollHolder:capacity(): number
	return 19
end

function ScrollHolder:onDetach()
	Bag.onDetach(self)
	local BeaconOfReturning = J.BeaconOfReturning
	for _, item in self.items do
		if Class.isA(item, BeaconOfReturning) and item.returnDepth ~= -1 then
			local Notes = J.Notes
			Notes.remove(Notes.Landmark.BEACON_LOCATION, item.returnDepth)
			item.returnDepth = -1
		end
	end
end

function ScrollHolder:value(): number
	return 40
end

return ScrollHolder
