-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Image.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `texture` and `frame` share their names with methods, so the fields are
-- `_texture` and `_frame` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Visual = J.Visual
local Image = Class.new("com.watabou.noosa.Image", Visual)

-- new Image(), new Image(Image src), new Image(Object tx), new Image(tx, left, top, width, height)
function Image:init(tx: any?, left: number?, top: number?, width: number?, height: number?)
	Visual.init(self, 0, 0, 0, 0)
	self._texture = nil
	self._frame = nil
	self.flipHorizontal = false
	self.flipVertical = false
	self.vertices = J.JArray.new(16, 0)
	self.dirty = false
	if tx == nil then
		return
	end
	if Class.isA(tx, Image) then
		self:copy(tx)
		return
	end
	self:texture(tx)
	if left ~= nil then
		self:frame(
			self._texture:uvRect(left, top :: number, left + (width :: number), (top :: number) + (height :: number))
		)
	end
end

function Image:texture(tx: any)
	self._texture = if Class.isA(tx, J.SmartTexture) then tx else J.TextureCache.get(tx)
	self:frame(Class.make(J.RectF, 0, 0, 1, 1))
end

-- frame(RectF), frame(left, top, width, height), or frame() for a copy of the frame
function Image:frame(a: any?, top: number?, width: number?, height: number?): any
	if a == nil then
		return Class.make(J.RectF, self._frame)
	end
	if type(a) == "number" then
		self:frame(self._texture:uvRect(a, top :: number, a + (width :: number), (top :: number) + (height :: number)))
		return nil
	end
	self._frame = a
	self._width = a:width() * self._texture.width
	self._height = a:height() * self._texture.height
	self:updateFrame()
	self:updateVertices()
	return nil
end

function Image:copy(other: any)
	self._texture = other._texture
	self._frame = Class.make(J.RectF, other._frame)

	self._width = other._width
	self._height = other._height

	self.scale = other.scale

	self:updateFrame()
	self:updateVertices()

	self.rm, self.gm, self.bm, self.am = other.rm, other.gm, other.bm, other.am
	self.ra, self.ga, self.ba, self.aa = other.ra, other.ga, other.ba, other.aa
end

function Image:updateFrame()
	local v, frame = self.vertices, self._frame
	if self.flipHorizontal then
		v[2] = frame.right
		v[6] = frame.left
		v[10] = frame.left
		v[14] = frame.right
	else
		v[2] = frame.left
		v[6] = frame.right
		v[10] = frame.right
		v[14] = frame.left
	end
	if self.flipVertical then
		v[3] = frame.bottom
		v[7] = frame.bottom
		v[11] = frame.top
		v[15] = frame.top
	else
		v[3] = frame.top
		v[7] = frame.top
		v[11] = frame.bottom
		v[15] = frame.bottom
	end
	self.dirty = true
end

function Image:updateVertices()
	local v = self.vertices
	v[0] = 0
	v[1] = 0

	v[4] = self._width
	v[5] = 0

	v[8] = self._width
	v[9] = self._height

	v[12] = 0
	v[13] = self._height

	self.dirty = true
end

function Image:draw()
	if self._texture == nil then
		return
	end

	Visual.draw(self)

	self.dirty = false

	local script = J.NoosaScript.get()

	self._texture:bind()

	script:camera(self:camera())

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	script:drawQuad(self._texture, self.vertices)
end

function Image:destroy()
	Visual.destroy(self)
end

return Image
