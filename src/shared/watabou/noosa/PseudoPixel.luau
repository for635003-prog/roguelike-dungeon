-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/PseudoPixel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local PseudoPixel = Class.new("com.watabou.noosa.PseudoPixel", Image)

-- new PseudoPixel() or new PseudoPixel(x, y, rgbColor)
function PseudoPixel:init(x: number?, y: number?, color: number?)
	Image.init(self, J.TextureCache.createSolid(0xFFFFFFFF))
	if x ~= nil then
		self.x = x
		self.y = y :: number
		self:color(color :: number)
	end
end

-- size(w, h) or size(value)
function PseudoPixel:size(w: number, h: number?)
	if h == nil then
		self.scale:set(w)
	else
		self.scale:set(w, h)
	end
end

return PseudoPixel
