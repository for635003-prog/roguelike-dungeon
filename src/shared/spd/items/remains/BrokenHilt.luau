-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/BrokenHilt.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RemainsItem = J.RemainsItem
local BrokenHilt = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.BrokenHilt", RemainsItem)

function BrokenHilt:init()
	RemainsItem.init(self)
	self._image = J.ItemSpriteSheet.BROKEN_HILT
end

function BrokenHilt:doEffect(hero: any)
	J.Buff.affect(hero, J.PhysicalEmpower):set(math.max(2, hero.lvl // 3), 2)
	J.Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)
end

return BrokenHilt
