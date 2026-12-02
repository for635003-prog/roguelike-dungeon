-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/CircleArc.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The arc is the original's triangle fan: updateTriangles fills `verticesBuffer` (x, y, u, v per
-- vertex) and `indices` (JArrays standing for the FloatBuffer and ShortBuffer) as the original
-- does, and draw shows it through FanTexture, painted again whenever the sweep changed
-- (docs/DECISIONS.md A3). show(Visual, duration) and show(Group, PointF, duration) are one show().

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Visual = J.Visual
local CircleArc = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.CircleArc", Visual)

-- more triangles means a more precise visual
function CircleArc:init(triangles: number, radius: number)
	Visual.init(self, 0, 0, 0, 0)

	self.duration = 0
	self.lifespan = 0
	-- 1f is an entire 360 degree sweep
	self.sweep = 0
	self.dirty = false
	self.lightMode = true

	self.texture = J.TextureCache.createSolid(0xFFFFFFFF)

	self.nTris = triangles
	self.rad = f32(radius)

	local JArray = J.JArray
	self.vertices = JArray.new(4, 0)
	self.verticesBuffer = JArray.new((self.nTris * 2 + 1) * 4, 0)
	self.indices = JArray.new(self.nTris * 3, 0)

	self.sweep = 1
	self.fan = nil
	self:updateTriangles()
end

-- color(int color, boolean lightMode); Visual's color(int) and color(r, g, b) otherwise
function CircleArc:color(color: number, lightMode: any, b: number?): any
	if type(lightMode) ~= "boolean" then
		Visual.color(self, color, lightMode, b)
		return nil
	end
	self.lightMode = lightMode
	self:hardlight(color)

	return self
end

function CircleArc:show(a: any, b: any, c: number?): any
	if c == nil then
		self:point(a:center())
		a.parent:addToBack(self)
		self.duration = f32(b)
	else
		self:point(b)
		a:add(self)
		self.duration = f32(c)
	end

	self.lifespan = self.duration

	return self
end

function CircleArc:setSweep(sweep: number)
	if sweep ~= self.sweep then
		self.sweep = f32(sweep)
		self.dirty = true
	end
end

function CircleArc:getSweep(): number
	return self.sweep
end

function CircleArc:updateTriangles()
	self.dirty = false

	local v, buf, indices = self.vertices, self.verticesBuffer, self.indices
	local vp, ip = 0, 0
	local function put()
		buf[vp], buf[vp + 1], buf[vp + 2], buf[vp + 3] = v[0], v[1], v[2], v[3]
		vp += 4
	end

	v[0] = 0
	v[1] = 0
	v[2] = f32(0.25)
	v[3] = 0
	put()

	v[2] = f32(0.75)
	v[3] = 0

	local nTris, sweep, rad = self.nTris, self.sweep, self.rad
	local PI = math.pi
	local PI_F = f32(3.1415926)
	-- starting position is very top by default, use angle to adjust this.
	local start = 2 * (PI - PI * sweep) - PI / 2.0

	for i = 0, nTris - 1 do
		local a = start + i * PI * 2 / nTris * sweep
		v[0] = f32(f32(math.cos(a)) * rad)
		v[1] = f32(f32(math.sin(a)) * rad)
		put()

		a += f32(f32(f32(f32(PI_F * 2) / nTris)) * sweep)
		v[0] = f32(f32(math.cos(a)) * rad)
		v[1] = f32(f32(math.sin(a)) * rad)
		put()

		indices[ip], indices[ip + 1], indices[ip + 2] = 0, 1 + i * 2, 2 + i * 2
		ip += 3
	end

	if self.fan ~= nil then
		J.FanTexture.paint(self.fan, buf, indices, nTris * 3, self.texture)
	end
end

function CircleArc:update()
	Visual.update(self)

	if self.duration > 0 then
		self.lifespan = f32(self.lifespan - J.Game.elapsed)
		if self.lifespan > 0 then
			self.sweep = f32(self.lifespan / self.duration)
			self.dirty = true
		else
			self:killAndErase()
		end
	end
end

function CircleArc:draw()
	Visual.draw(self)

	if self.dirty then
		self:updateTriangles()
	end
	if self.fan == nil then
		self.fan = J.FanTexture.new(self.rad)
		J.FanTexture.paint(self.fan, self.verticesBuffer, self.indices, self.nTris * 3, self.texture)
	end

	local Blending = J.Blending
	if self.lightMode then
		Blending.setLightMode()
	end

	local script = J.NoosaScript.get()

	self.texture:bind()

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	script:camera(self._camera)
	script:drawQuad(self.fan.texture, self.fan.quad)

	if self.lightMode then
		Blending.setNormalMode()
	end
end

return CircleArc
