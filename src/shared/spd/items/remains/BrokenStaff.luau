-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/BrokenStaff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RemainsItem = J.RemainsItem
local BrokenStaff = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.BrokenStaff", RemainsItem)

function BrokenStaff:init()
	RemainsItem.init(self)
	self._image = J.ItemSpriteSheet.BROKEN_STAFF
end

function BrokenStaff:doEffect(hero: any)
	hero.belongings:charge(1)
	J.ScrollOfRecharging.charge(hero)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
end

return BrokenStaff
