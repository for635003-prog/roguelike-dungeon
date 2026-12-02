-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Tag.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- createChildren runs before the constructor body (Component's), so the hardlight it gives the
-- chrome uses r, g and b still 0, as in the original.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Button = J.Button
local Tag = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Tag", Button)

Tag.SIZE = 24

local function channels(color: number): (number, number, number)
	local c = J.Jm.i32(color)
	return f32(bit32.arshift(c, 16) / 255),
		f32(bit32.band(bit32.rshift(c % 4294967296, 8), 0xFF) / 255),
		f32(bit32.band(c % 4294967296, 0xFF) / 255)
end

function Tag:init(color: number)
	self.r, self.g, self.b = 0, 0, 0
	Button.init(self)
	self.lightness = 0
	self.flipped = false

	self.r, self.g, self.b = channels(color)
end

function Tag:createChildren()
	Button.createChildren(self)

	local Chrome = J.Chrome
	self.bg = Chrome.get(Chrome.Type.TAG)
	self.bg:hardlight(self.r, self.g, self.b)
	self:add(self.bg)
end

function Tag:onClick()
	J.GameScene.tagDisappeared = false
end

function Tag:layout()
	Button.layout(self)

	local bg = self.bg
	bg.x = self.x
	bg.y = self.y
	bg:size(self._width, self._height)
end

function Tag:flash()
	self.lightness = 1
end

function Tag:flip(value: boolean)
	self.flipped = value
	self.bg:flipHorizontal(value)
	self:layout()
end

function Tag:setColor(color: number)
	self.r, self.g, self.b = channels(color)
	self.bg:hardlight(self.r, self.g, self.b)
end

function Tag:brightnessWithColor(brightness: number)
	self.lightness = 0
	self.bg:hardlight(self.r * brightness, self.g * brightness, self.b * brightness)
end

function Tag:update()
	Button.update(self)

	if self.visible and self.lightness > 0.5 then
		self.lightness = f32(self.lightness - J.Game.elapsed)
		local lightness = self.lightness
		local bg = self.bg
		if lightness > 0.5 then
			local v = 2 * lightness - 1
			bg.ra, bg.ga, bg.ba = v, v, v
			bg.rm = 2 * self.r * (1 - lightness)
			bg.gm = 2 * self.g * (1 - lightness)
			bg.bm = 2 * self.b * (1 - lightness)
		else
			bg:hardlight(self.r, self.g, self.b)
		end
	end
end

return Tag
