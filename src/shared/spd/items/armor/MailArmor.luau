-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/MailArmor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Armor = J.Armor
local MailArmor = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.MailArmor", Armor)

function MailArmor:init()
	Armor.init(self, 3)
	self._image = J.ItemSpriteSheet.ARMOR_MAIL or 0
end

return MailArmor
