-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/HealthBar.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- level(float), level(health, shield, DOT) and level(Char) are one method, told apart by the
-- arguments (a table is a char). The fields Bg, Shld, Hp and Dot keep the original's names.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local HealthBar = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.HealthBar", Component)

local COLOR_BG = 0xFFAA0000
local COLOR_HP = 0xFF00EE00
local COLOR_SHLD = 0xFFFFFFFF
local COLOR_DOT = 0x66000000

local HEIGHT = 2

function HealthBar:init()
	self.health = 0
	self.shield = 0
	self.incomingDOT = 0
	Component.init(self)
end

function HealthBar:createChildren()
	local ColorBlock = J.ColorBlock
	self.Bg = Class.make(ColorBlock, 1, 1, COLOR_BG)
	self:add(self.Bg)

	self.Shld = Class.make(ColorBlock, 1, 1, COLOR_SHLD)
	self:add(self.Shld)

	self.Hp = Class.make(ColorBlock, 1, 1, COLOR_HP)
	self:add(self.Hp)

	self.Dot = Class.make(ColorBlock, 1, 1, COLOR_DOT)
	self:add(self.Dot)

	self._height = HEIGHT
end

function HealthBar:layout()
	local Bg, Shld, Hp, Dot = self.Bg, self.Shld, self.Hp, self.Dot
	local x, y = self.x, self.y
	Bg.x, Shld.x, Hp.x, Dot.x = x, x, x, x
	Bg.y, Shld.y, Hp.y, Dot.y = y, y, y, y

	local width, height = self._width, self._height
	Bg:size(width, height)

	--logic here rounds up to the nearest pixel
	local pixelWidth = width
	if self:camera() ~= nil then
		pixelWidth = f32(pixelWidth * self:camera():zoom())
	end
	Shld:size(f32(width * math.ceil(f32(self.shield * pixelWidth)) / pixelWidth), height)
	Hp:size(f32(width * math.ceil(f32(self.health * pixelWidth)) / pixelWidth), height)
	Dot:size(f32(width * math.ceil(f32(self.incomingDOT * pixelWidth)) / pixelWidth), height)
	Dot.scale.x = math.min(Dot.scale.x, Shld.scale.x) --DOT darken can't go outside of HP bar
	Dot.x += Shld:width() - Dot:width()
end

-- level(value), level(health, shield, DOT) and level(Char c)
function HealthBar:level(a: any, shield: number?, DOT: number?)
	if type(a) == "table" then
		local c = a
		local health = c.HP
		local sh = c:shielding()
		local incomingDot = c:incomingDOT()
		local max = math.max(health + sh, c.HT)
		self:level(f32(health / max), f32((health + sh) / max), f32(incomingDot / max))
		return
	elseif a == nil then
		-- level(Char) with a null char does nothing
		return
	end
	self.health = a
	self.shield = shield or 0
	self.incomingDOT = DOT or 0
	self:layout()
end

return HealthBar
