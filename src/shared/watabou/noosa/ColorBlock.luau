-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/ColorBlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local ColorBlock = Class.new("com.watabou.noosa.ColorBlock", Image)
Class.implements(ColorBlock, J.Resizable)

-- new ColorBlock(width, height, argbColor)
function ColorBlock:init(width: number, height: number, color: number)
	Image.init(self, J.TextureCache.createSolid(color))
	self.scale:set(width, height)
	self.origin:set(0, 0)
end

function ColorBlock:size(width: number, height: number)
	self.scale:set(width, height)
end

function ColorBlock:width(): number
	return self.scale.x
end

function ColorBlock:height(): number
	return self.scale.y
end

return ColorBlock
