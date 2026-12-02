-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bags/MagicalHolster.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Bag = J.Bag
local MagicalHolster = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bags.MagicalHolster", Bag)

MagicalHolster.HOLSTER_SCALE_FACTOR = Jm.f32(0.85)
MagicalHolster.HOLSTER_DURABILITY_FACTOR = Jm.f32(1.2)

function MagicalHolster:init()
	Bag.init(self)
	self._image = J.ItemSpriteSheet.HOLSTER or 0
end

function MagicalHolster:canHold(item: any): boolean
	if Class.isA(item, J.Wand) or Class.isA(item, J.MissileWeapon) or Class.isA(item, J.Bomb) then
		return Bag.canHold(self, item)
	else
		return false
	end
end

function MagicalHolster:capacity(): number
	return 19
end

function MagicalHolster:collect(container: any?): boolean
	if container == nil then
		return J.Item.collect(self)
	end
	if Bag.collect(self, container) then
		if self.owner ~= nil then
			local Wand = J.Wand
			local MissileWeapon = J.MissileWeapon
			for _, item in self.items do
				if Class.isA(item, Wand) then
					item:charge(self.owner, MagicalHolster.HOLSTER_SCALE_FACTOR)
				elseif Class.isA(item, MissileWeapon) then
					item.holster = true
				end
			end
		end
		return true
	else
		return false
	end
end

function MagicalHolster:onDetach()
	Bag.onDetach(self)
	local Wand = J.Wand
	local MissileWeapon = J.MissileWeapon
	for _, item in self.items do
		if Class.isA(item, Wand) then
			item:stopCharging()
		elseif Class.isA(item, MissileWeapon) then
			item.holster = false
		end
	end
end

function MagicalHolster:value(): number
	return 60
end

return MagicalHolster
