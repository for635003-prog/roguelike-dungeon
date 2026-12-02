-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Flare.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rays are the original's triangle fan: its vertices (x, y, u, v) and indices are built as the
-- original builds them, into `vertices` and `indices` (JArrays standing for the FloatBuffer and
-- ShortBuffer), and drawn through FanTexture, which rasterises the fan over the gradient texture
-- (docs/DECISIONS.md A3). show(Visual, duration) and show(Group, PointF, duration) are one show().

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Visual = J.Visual
local Flare = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Flare", Visual)

local PI = f32(3.1415926)

function Flare:init(nRays: number, radius: number)
	Visual.init(self, 0, 0, 0, 0)

	self.duration = 0
	self.lifespan = 0
	self.lightMode = true

	local gradient = J.JArray.of(0xFFFFFFFF, 0xBBFFFFFF, 0x88FFFFFF, 0x00FFFF, 0x00FFFFFF)
	self.texture = J.TextureCache.createGradient(gradient)

	self.nRays = nRays

	self.angle = 45
	self.angularSpeed = 180

	local JArray = J.JArray
	local vertices = JArray.new((nRays * 2 + 1) * 4, 0)
	local indices = JArray.new(nRays * 3, 0)
	self.vertices = vertices
	self.indices = indices

	local vp, ip = 0, 0
	local function put(x: number, y: number, u: number, v: number)
		vertices[vp], vertices[vp + 1], vertices[vp + 2], vertices[vp + 3] = x, y, u, v
		vp += 4
	end

	put(0, 0, 0.25, 0)

	for i = 0, nRays - 1 do
		local a = f32(f32(f32(i * PI) * 2) / nRays)
		put(f32(f32(math.cos(a)) * radius), f32(f32(math.sin(a)) * radius), 0.75, 0)

		a = f32(a + f32(f32(f32(PI * 2) / nRays) / 2))
		put(f32(f32(math.cos(a)) * radius), f32(f32(math.sin(a)) * radius), 0.75, 0)

		indices[ip], indices[ip + 1], indices[ip + 2] = 0, 1 + i * 2, 2 + i * 2
		ip += 3
	end

	self.radius = radius
	self.fan = nil
end

-- color(int color, boolean lightMode); Visual's color(int) and color(r, g, b) otherwise
function Flare:color(color: number, lightMode: any, b: number?): any
	if type(lightMode) ~= "boolean" then
		Visual.color(self, color, lightMode, b)
		return nil
	end
	self.lightMode = lightMode
	self:hardlight(color)

	return self
end

function Flare:show(a: any, b: any, c: number?): any
	if c == nil then
		local visual, duration = a, b
		if Class.isA(visual, J.CharSprite) then
			self:point(visual:destinationCenter())
		else
			self:point(visual:center())
		end
		visual.parent:addToBack(self)
		self.duration = f32(duration)
	else
		self:point(b)
		a:add(self)
		self.duration = f32(c)
	end

	self.lifespan = self.duration
	if self.lifespan > 0 then
		self.scale:set(0)
	end

	return self
end

function Flare:update()
	Visual.update(self)

	if self.duration > 0 then
		self.lifespan = f32(self.lifespan - J.Game.elapsed)
		if self.lifespan > 0 then
			local p = f32(1 - f32(self.lifespan / self.duration)) -- 0 -> 1
			p = if p < f32(0.25) then f32(p * 4) else f32(f32(1 - p) * f32(1.333))
			self.scale:set(p)
			self:alpha(p)
		else
			self:killAndErase()
		end
	end
end

function Flare:draw()
	Visual.draw(self)
	if self.lightMode then
		local Blending = J.Blending
		Blending.setLightMode()
		self:drawRays()
		Blending.setNormalMode()
	else
		self:drawRays()
	end
end

function Flare:drawRays()
	local fan = self.fan
	if fan == nil then
		fan = J.FanTexture.new(self.radius)
		J.FanTexture.paint(fan, self.vertices, self.indices, self.nRays * 3, self.texture)
		self.fan = fan
	end

	local script = J.NoosaScript.get()

	self.texture:bind()

	script:model(self.matrix)
	script:lighting(self.rm, self.gm, self.bm, self.am, self.ra, self.ga, self.ba, self.aa)

	script:camera(self._camera)
	script:drawQuad(fan.texture, fan.quad)
end

return Flare
