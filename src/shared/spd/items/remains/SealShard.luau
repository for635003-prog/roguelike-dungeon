-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/SealShard.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RemainsItem = J.RemainsItem
local SealShard = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.SealShard", RemainsItem)

function SealShard:init()
	RemainsItem.init(self)
	self._image = J.ItemSpriteSheet.SEAL_SHARD
end

function SealShard:doEffect(hero: any)
	local shield = J.Jm.round(J.Jm.f32(hero.HT / 5))
	J.Buff.affect(hero, J.Barrier):incShield(shield)
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shield), J.FloatingText.SHIELDING)
	J.Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)
end

return SealShard
