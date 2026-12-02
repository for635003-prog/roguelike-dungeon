-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/keys/GoldenKey.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Key = J.Key
local GoldenKey = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.keys.GoldenKey", Key)

-- GoldenKey() and GoldenKey(depth)
function GoldenKey:init(depth: number?)
	Key.init(self)
	self._image = J.ItemSpriteSheet.GOLDEN_KEY or 0
	self.depth = depth or 0
end

return GoldenKey
