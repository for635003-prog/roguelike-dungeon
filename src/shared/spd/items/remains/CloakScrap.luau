-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/CloakScrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RemainsItem = J.RemainsItem
local CloakScrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.CloakScrap", RemainsItem)

function CloakScrap:init()
	RemainsItem.init(self)
	self._image = J.ItemSpriteSheet.CLOAK_SCRAP
end

function CloakScrap:doEffect(hero: any)
	J.ArtifactRecharge.chargeArtifacts(hero, 4)
	J.ScrollOfRecharging.charge(hero)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
end

return CloakScrap
