-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Halo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `radius` shares its name with the method radius(float), so it is `_radius`;
-- `brightness` is `_brightness` beside it, as SuperNovaTracker reads it (docs/PORTING.md section 9).
-- The texture is the original's: 64 circles of alpha 8 drawn over each other into a 257 x 257
-- pixmap by libGDX's own circle fill (Pixmap.fillCircle), once, and shared by every halo.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local Halo = Class.new("com.watabou.noosa.Halo", Image)

-- the cache key is the class itself, as in Java
local CACHE_KEY = Halo

Halo.RADIUS = 128

-- new Halo() or new Halo(float radius, int color, float brightness)
function Halo:init(radius: number?, color: number?, brightness: number?)
	Image.init(self)
	self._radius = Halo.RADIUS
	self._brightness = 1

	local TextureCache = J.TextureCache
	if not TextureCache.contains(CACHE_KEY) then
		local RADIUS = Halo.RADIUS
		local pixmap = TextureCache.create(CACHE_KEY, 2 * RADIUS + 1, 2 * RADIUS + 1)._bitmap
		pixmap:setColor(0x00000000)
		pixmap:fill()
		pixmap:setColor(0xFFFFFF08)
		for i = 0, RADIUS - 1, 2 do
			pixmap:fillCircle(RADIUS, RADIUS, RADIUS - i)
		end
	end
	self:texture(CACHE_KEY)

	if radius ~= nil then
		self:hardlight(color :: number)
		self._brightness = brightness :: number
		self:alpha(self._brightness)
		self:radius(radius)
	end
end

-- point(x, y) centres the halo there; point() and point(PointF) are Visual's
function Halo:point(x: any?, y: number?): any
	if y == nil then
		return Image.point(self, x)
	end
	self.x = x - (self:width() / 2)
	self.y = y - (self:height() / 2)
	return self
end

-- alpha(value) also keeps the brightness; alpha() reads it, as Visual's
function Halo:alpha(value: number?): number
	if value == nil then
		return Image.alpha(self)
	end
	self._brightness = value
	return Image.alpha(self, value)
end

function Halo:radius(value: number)
	self._radius = value
	self.scale:set(value / Halo.RADIUS)
end

return Halo
