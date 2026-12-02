-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/MetalShard.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local MetalShard = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.MetalShard", Item)

function MetalShard:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.SHARD or 0
	self.stackable = true
end

function MetalShard:isUpgradable(): boolean
	return false
end

function MetalShard:isIdentified(): boolean
	return true
end

function MetalShard:value(): number
	return self._quantity * 50
end

function MetalShard:energyVal(): number
	return self._quantity * 3
end

return MetalShard
