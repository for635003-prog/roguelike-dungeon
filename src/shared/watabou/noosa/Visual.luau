-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Visual.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Gizmo = J.Gizmo
local Visual = Class.new("com.watabou.noosa.Visual", Gizmo)

-- new Visual(x, y, width, height)
function Visual:init(x: number?, y: number?, width: number?, height: number?)
	Gizmo.init(self)
	self.x = x or 0
	self.y = y or 0
	self._width = width or 0
	self._height = height or 0

	local PointF = J.PointF
	self.scale = Class.make(PointF, 1, 1)
	self.origin = Class.make(PointF)

	self.matrix = J.JArray.new(16, 0)

	self:resetColor()

	self.speed = Class.make(PointF)
	self.acc = Class.make(PointF)

	self.angle = 0
	self.angularSpeed = 0

	self._lastX, self._lastY, self._lastW, self._lastH, self._lastA = 0, 0, 0, 0, 0
	self._lastScaleX, self._lastScaleY, self._lastOriginX, self._lastOriginY = 0, 0, 0, 0
	-- the first draw always builds the matrix (Java's zero-filled matrix would draw nothing)
	self._matrixBuilt = false
end

function Visual:update()
	self:updateMotion()
end

-- draw(): rebuilds the matrix only when the transform changed, as the original caches it
function Visual:draw()
	local scale, origin = self.scale, self.origin
	if
		not self._matrixBuilt
		or self._lastX ~= self.x
		or self._lastY ~= self.y
		or self._lastW ~= self._width
		or self._lastH ~= self._height
		or self._lastA ~= self.angle
		or self._lastScaleX ~= scale.x
		or self._lastScaleY ~= scale.y
		or self._lastOriginX ~= origin.x
		or self._lastOriginY ~= origin.y
	then
		self._matrixBuilt = true
		self._lastX = self.x
		self._lastY = self.y
		self._lastW = self._width
		self._lastH = self._height
		self._lastA = self.angle
		self._lastScaleX = scale.x
		self._lastScaleY = scale.y
		self._lastOriginX = origin.x
		self._lastOriginY = origin.y
		self:updateMatrix()
	end
end

function Visual:updateMatrix()
	local Matrix = J.Matrix
	local m = self.matrix
	Matrix.setIdentity(m)
	Matrix.translate(m, self.x, self.y)
	local origin = self.origin
	if origin.x ~= 0 or origin.y ~= 0 then
		Matrix.translate(m, origin.x, origin.y)
	end
	if self.angle ~= 0 then
		Matrix.rotate(m, self.angle)
	end
	local scale = self.scale
	if scale.x ~= 1 or scale.y ~= 1 then
		Matrix.scale(m, scale.x, scale.y)
	end
	if origin.x ~= 0 or origin.y ~= 0 then
		Matrix.translate(m, -origin.x, -origin.y)
	end
end

-- point() returns a new PointF; point(p) moves to a Point or PointF and returns it
function Visual:point(p: any?): any
	if p == nil then
		return Class.make(J.PointF, self.x, self.y)
	end
	self.x = p.x
	self.y = p.y
	return p
end

-- center() returns the centre; center(PointF) centres on a point; center(Visual) returns the point
-- that centres that visual on this one
function Visual:center(p: any?): any
	if p == nil then
		return Class.make(J.PointF, self.x + self:width() / 2, self.y + self:height() / 2)
	elseif Class.isA(p, Visual) then
		return Class.make(J.PointF, self.x + (self:width() - p:width()) / 2, self.y + (self:height() - p:height()) / 2)
	end
	self.x = p.x - self:width() / 2
	self.y = p.y - self:height() / 2
	return p
end

function Visual:originToCenter()
	self.origin:set(self._width / 2, self._height / 2)
end

-- width() and height(). Java's fields `width`/`height` share these names, so the fields are
-- `_width`/`_height` (docs/PORTING.md section 9).
-- width * scale.x in Java's floats: a float product, as the original's
function Visual:width(): number
	return f32(self._width * self.scale.x)
end

function Visual:height(): number
	return f32(self._height * self.scale.y)
end

function Visual:updateMotion()
	local elapsed = J.Game.elapsed
	local speed, acc = self.speed, self.acc
	if acc.x ~= 0 then
		speed.x += acc.x * elapsed
	end
	if speed.x ~= 0 then
		self.x += speed.x * elapsed
	end
	if acc.y ~= 0 then
		speed.y += acc.y * elapsed
	end
	if speed.y ~= 0 then
		self.y += speed.y * elapsed
	end
	if self.angularSpeed ~= 0 then
		self.angle += self.angularSpeed * elapsed
	end
end

-- alpha(value) sets it; alpha() reads it
function Visual:alpha(value: number?): number
	if value ~= nil then
		self.am = value
		self.aa = 0
		return value
	end
	return self.am + self.aa
end

function Visual:invert()
	self.rm, self.gm, self.bm = -1, -1, -1
	self.ra, self.ga, self.ba = 1, 1, 1
end

function Visual:lightness(value: number)
	if value < 0.5 then
		local v = value * 2
		self.rm, self.gm, self.bm = v, v, v
		self.ra, self.ga, self.ba = 0, 0, 0
	else
		local m = 2 - value * 2
		local a = value * 2 - 1
		self.rm, self.gm, self.bm = m, m, m
		self.ra, self.ga, self.ba = a, a, a
	end
end

function Visual:brightness(value: number)
	self.rm, self.gm, self.bm = value, value, value
end

-- tint(r, g, b, strength), tint(color, strength), tint(argbColor)
function Visual:tint(a: number, b: number?, c: number?, d: number?)
	if c ~= nil then
		local strength = d :: number
		local m = 1 - strength
		self.rm, self.gm, self.bm = m, m, m
		self.ra = a * strength
		self.ga = (b :: number) * strength
		self.ba = c * strength
		return
	end
	local band, rshift = bit32.band, bit32.rshift
	local color = a % 4294967296
	if b ~= nil then
		local strength = b
		local m = 1 - strength
		self.rm, self.gm, self.bm = m, m, m
		self.ra = band(rshift(color, 16), 0xFF) / 255 * strength
		self.ga = band(rshift(color, 8), 0xFF) / 255 * strength
		self.ba = band(color, 0xFF) / 255 * strength
		return
	end
	-- color must include an alpha component (e.g. 0x80FF0000 for red at 0.5 strength)
	self:tint(band(color, 0xFFFFFF), band(rshift(color, 24), 0xFF) / 255)
end

-- color(r, g, b) or color(rgbInt)
function Visual:color(r: number, g: number?, b: number?)
	if g == nil then
		local band, rshift = bit32.band, bit32.rshift
		local color = r % 4294967296
		self:color(band(rshift(color, 16), 0xFF) / 255, band(rshift(color, 8), 0xFF) / 255, band(color, 0xFF) / 255)
		return
	end
	self.rm, self.gm, self.bm = 0, 0, 0
	self.ra, self.ga, self.ba = r, g, b
end

-- hardlight(r, g, b) or hardlight(rgbInt). The int form does not mask the red byte, as the
-- original does not (callers pass 0xRRGGBB).
function Visual:hardlight(r: number, g: number?, b: number?)
	if g == nil then
		local color = J.Jm.i32(r)
		self:hardlight(
			bit32.arshift(color, 16) / 255,
			bit32.band(bit32.rshift(color % 4294967296, 8), 0xFF) / 255,
			bit32.band(color % 4294967296, 0xFF) / 255
		)
		return
	end
	self.ra, self.ga, self.ba = 0, 0, 0
	self.rm, self.gm, self.bm = r, g, b
end

function Visual:resetColor()
	self.rm, self.gm, self.bm, self.am = 1, 1, 1, 1
	self.ra, self.ga, self.ba, self.aa = 0, 0, 0, 0
end

function Visual:overlapsPoint(x: number, y: number): boolean
	return x >= self.x
		and x < self.x + self._width * self.scale.x
		and y >= self.y
		and y < self.y + self._height * self.scale.y
end

function Visual:overlapsScreenPoint(x: number, y: number): boolean
	local c = self:camera()
	if c == nil then
		return false
	end
	if not c:hitTest(x, y) then
		return false
	end
	local p = c:screenToCamera(x, y)
	return self:overlapsPoint(p.x, p.y)
end

-- true if its bounding box intersects its camera's bounds
function Visual:isVisible(): boolean
	local c = self:camera()
	if c == nil or not self.visible then
		return false
	end
	-- FIXME, the below calculations ignore angle, so assume visible if angle != 0
	if self.angle ~= 0 then
		return true
	end
	-- x coord
	if self.x > c.scroll.x + c.width then
		return false
	elseif not (self.x >= c.scroll.x or self.x + self:width() >= c.scroll.x) then
		return false
	end
	-- y coord
	if self.y > c.scroll.y + c.height then
		return false
	elseif not (self.y >= c.scroll.y or self.y + self:height() >= c.scroll.y) then
		return false
	end
	return true
end

return Visual
