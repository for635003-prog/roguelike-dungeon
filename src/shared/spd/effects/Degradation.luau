-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Degradation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructor is private: weapon, armor, ring and wand make one.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Group = J.Group
local Degradation = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Degradation", Group)

local WEAPON = { 2, -2, 1, -1, 0, 0, -1, 1, -2, 2, -2, 0, 0, 2 }

local ARMOR = { -2, -1, -1, -1, 1, -1, 2, -1, -2, 0, -1, 0, 0, 0, 1, 0, 2, 0, -1, 1, 1, 1, -1, 2, 0, 2, 1, 2 }

local RING = { 0, -1, -1, 0, 0, 0, 1, 0, -1, 1, 1, 1, -1, 2, 0, 2, 1, 2 }

local WAND = { 2, -2, 1, -1, 0, 0, -1, 1, -2, 2, 1, -2, 2, -1 }

function Degradation.weapon(p: any): any
	return Class.make(Degradation, p, WEAPON)
end

function Degradation.armor(p: any): any
	return Class.make(Degradation, p, ARMOR)
end

function Degradation.ring(p: any): any
	return Class.make(Degradation, p, RING)
end

function Degradation.wand(p: any): any
	return Class.make(Degradation, p, WAND)
end

function Degradation:init(p: any, matrix: { number })
	Group.init(self)
	for i = 1, #matrix, 2 do
		self:add(Class.make(Degradation.Speck, p.x, p.y, matrix[i], matrix[i + 1]))
		self:add(Class.make(Degradation.Speck, p.x, p.y, matrix[i], matrix[i + 1]))
	end
end

-- ---------- Degradation.Speck ----------

local PixelParticle = J.PixelParticle
local Speck = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Degradation$Speck", PixelParticle)
Degradation.Speck = Speck

local COLOR = 0xFF4422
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
function Degradation:update()
	Group.update(self)
	if self:countLiving() == 0 then
		self:killAndErase()
	end
end

function Degradation:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Group.draw(self)
	Blending.setNormalMode()
end

return Degradation
