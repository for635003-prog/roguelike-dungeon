-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/PinCushion.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local PinCushion = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.PinCushion", Buff)

function PinCushion:init()
	Buff.init(self)
	self.items = Class.make(J.ArrayList)
end

function PinCushion:stick(projectile: any)
	local items = self.items
	for i = 0, items:size() - 1 do
		if projectile:isSimilar(items:get(i)) then
			projectile:merge(items:get(i))
			items:set(i, projectile)
			if J.TippedDart.lostDarts > 0 then
				local d = Class.make(J.Dart)
				d:quantity(J.TippedDart.lostDarts)
				J.TippedDart.lostDarts = 0
				self:stick(d)
			end
			return
		end
	end
	items:add(projectile)
end

function PinCushion:grabOne(): any
	local item = self.items:removeAt(0)
	if self.items:isEmpty() then
		self:detach()
	end
	return item
end

function PinCushion:getStuckItems(): any
	return Class.make(J.ArrayList, self.items)
end

function PinCushion:detach()
	for _, item in self.items do
		J.Dungeon.level:drop(item, self.target.pos).sprite:drop()
	end
	Buff.detach(self)
end

local ITEMS = "items"

function PinCushion:storeInBundle(bundle: any)
	bundle:put(ITEMS, self.items)
	Buff.storeInBundle(self, bundle)
end

function PinCushion:restoreFromBundle(bundle: any)
	self.items = Class.make(J.ArrayList, bundle:getCollection(ITEMS))
	Buff.restoreFromBundle(self, bundle)
end

function PinCushion:icon(): number
	return J.BuffIndicator.PINCUSHION
end

function PinCushion:desc(): string
	local desc = J.Messages.get(self, "desc")
	for _, i in self.items do
		desc ..= "\n" .. i:title()
	end
	return desc
end

return PinCushion
