-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/GooBlob.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local GooBlob = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.GooBlob", Item)

function GooBlob:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.BLOB or 0
	self.stackable = true
end

function GooBlob:isUpgradable(): boolean
	return false
end

function GooBlob:isIdentified(): boolean
	return true
end

function GooBlob:value(): number
	return self._quantity * 30
end

function GooBlob:energyVal(): number
	return self._quantity * 3
end

return GooBlob
