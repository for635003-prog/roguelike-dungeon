-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Identification.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Group = J.Group
local Identification = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Identification", Group)

local DOTS = {
	-1,
	-3,
	0,
	-3,
	1,
	-3,
	-1,
	-2,
	1,
	-2,
	1,
	-1,
	0,
	0,
	1,
	0,
	0,
	1,
	0,
	3,
}

function Identification:init(p: any)
	Group.init(self)
	for i = 1, #DOTS, 2 do
		self:add(Class.make(Identification.Speck, p.x, p.y, DOTS[i], DOTS[i + 1]))
		self:add(Class.make(Identification.Speck, p.x, p.y, DOTS[i], DOTS[i + 1]))
	end
end

-- ---------- Identification.Speck ----------

local PixelParticle = J.PixelParticle
local Speck = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Identification$Speck", PixelParticle)
Identification.Speck = Speck

local COLOR = 0x4488CC
local SIZE = 3

function Speck:init(x0: number, y0: number, mx: number, my: number)
	PixelParticle.init(self)

	self:color(COLOR)

	local x1 = f32(x0 + mx * SIZE)
	local y1 = f32(y0 + my * SIZE)

	local p = Class.make(J.PointF):polar(J.Random.Float(f32(2 * J.PointF.PI)), 8)
	x0 = f32(x0 + p.x)
	y0 = f32(y0 + p.y)

	local dx = f32(x1 - x0)
	local dy = f32(y1 - y0)

	self.x = x0
	self.y = y0
	self.speed:set(dx, dy)
	self.acc:set(-dx / 4, -dy / 4)

	self.lifespan = 2
	self.left = self.lifespan
end

function Speck:update()
	PixelParticle.update(self)

	self.am = f32(1 - f32(math.abs(f32(self.left / self.lifespan) - 0.5) * 2))
	self.am = f32(self.am * self.am)
	self:size(f32(self.am * SIZE))
end

-- update, draw: the group's, as the original's
function Identification:update()
	Group.update(self)
	if self:countLiving() == 0 then
		self:killAndErase()
	end
end

function Identification:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Group.draw(self)
	Blending.setNormalMode()
end

return Identification
