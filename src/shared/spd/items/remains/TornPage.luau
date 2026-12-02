-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/TornPage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RemainsItem = J.RemainsItem
local TornPage = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.TornPage", RemainsItem)

function TornPage:init()
	RemainsItem.init(self)
	self._image = J.ItemSpriteSheet.TORN_PAGE
end

function TornPage:doEffect(hero: any)
	local toHeal = J.Jm.round(J.Jm.f32(hero.HT / 10))
	hero.HP = math.min(hero.HP + toHeal, hero.HT)
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(toHeal), J.FloatingText.HEALING)
	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
end

return TornPage
