-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/Embers.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Embers = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.Embers", Item)

function Embers:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.EMBER or 0

	self.unique = true
end

function Embers:isUpgradable(): boolean
	return false
end

function Embers:isIdentified(): boolean
	return true
end

function Embers:glowing(): any
	return Class.make(J.ItemSprite.Glowing, 0x660000, 3)
end

return Embers
