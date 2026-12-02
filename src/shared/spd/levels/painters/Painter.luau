-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/Painter.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static drawing methods are one function per name, told apart by their arguments as Java's
-- overloads are: set(level, cell, v), set(level, x, y, v), set(level, point, v);
-- fill(level, x, y, w, h, v), fill(level, rect, v), fill(level, rect, m, v),
-- fill(level, rect, l, t, r, b, v); fillEllipse and fillDiamond take (level, rect, v),
-- (level, rect, m, v) or (level, x, y, w, h, v). drawLine steps in float32 as the original does.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32
local abs, floor, sqrt = math.abs, math.floor, math.sqrt

local Painter = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.Painter")

-- Painters take a level and its collection of rooms, and paint all the specific tile values
-- public abstract boolean paint(Level level, ArrayList<Room> rooms)
function Painter:paint(_level: any, _rooms: any): boolean
	error("abstract method Painter.paint called on " .. tostring(Class.of(self)), 2)
end

-- set(level, cell, value), set(level, x, y, value), set(level, Point, value)
function Painter.set(level: any, a: any, b: number, c: number?)
	if c ~= nil then
		level.map[a + b * level:width()] = c
	elseif type(a) == "table" then
		level.map[a.x + a.y * level:width()] = b
	else
		level.map[a] = b
	end
end

local function fillRows(level: any, x: number, y: number, w: number, h: number, value: number)
	local width = level:width()
	local map = level.map
	local pos = y * width + x
	for _ = y, y + h - 1 do
		-- Arrays.fill(map, pos, pos + w, value)
		for i = pos, pos + w - 1 do
			map[i] = value
		end
		pos += width
	end
end

-- fill(level, x, y, w, h, value), fill(level, rect, value), fill(level, rect, m, value),
-- fill(level, rect, l, t, r, b, value)
function Painter.fill(level: any, a: any, b: number, c: number?, d: number?, e: number?, f: number?)
	if type(a) ~= "table" then
		fillRows(level, a, b, c :: number, d :: number, e :: number)
		return
	end
	local rect = a
	if c == nil then
		fillRows(level, rect.left, rect.top, rect:width(), rect:height(), b)
	elseif d == nil then
		local m = b
		fillRows(level, rect.left + m, rect.top + m, rect:width() - m * 2, rect:height() - m * 2, c)
	else
		local l, t, r, bottom = b, c, d, e :: number
		fillRows(level, rect.left + l, rect.top + t, rect:width() - (l + r), rect:height() - (t + bottom), f :: number)
	end
end

function Painter.drawLine(level: any, from: any, to: any, value: number)
	local x = from.x
	local y = from.y
	local dx = to.x - from.x
	local dy = to.y - from.y

	local movingbyX = abs(dx) >= abs(dy)
	-- normalize
	if movingbyX then
		dy = f32(dy / abs(dx))
		dx = f32(dx / abs(dx))
	else
		dx = f32(dx / abs(dy))
		dy = f32(dy / abs(dy))
	end

	Painter.set(level, Jm.round(x), Jm.round(y), value)
	while (movingbyX and to.x ~= x) or (not movingbyX and to.y ~= y) do
		x = f32(x + dx)
		y = f32(y + dy)
		Painter.set(level, Jm.round(x), Jm.round(y), value)
	end
end

local function ellipse(level: any, x: number, y: number, w: number, h: number, value: number)
	-- radii
	local radH = f32(h / 2)
	local radW = f32(w / 2)

	-- fills each row of the ellipse from top to bottom
	for i = 0, h - 1 do
		-- y coordinate of the row for determining ellipsis width
		-- always want to test the middle of a tile, hence the 0.5 shift
		local rowY = -radH + 0.5 + i

		-- equation is derived from ellipsis formula: y^2/radH^2 + x^2/radW^2 = 1
		-- solves for x and then doubles to get the width
		local rowW = 2.0 * sqrt((radW * radW) * (1.0 - (rowY * rowY) / (radH * radH)))

		-- need to round to nearest even or odd number, depending on width
		if w % 2 == 0 then
			rowW = Jm.round(rowW / 2.0) * 2.0
		else
			rowW = floor(rowW / 2.0) * 2.0
			rowW += 1
		end

		local cell = x + Jm.idiv(w - Jm.toInt(rowW), 2) + ((y + i) * level:width())
		local map = level.map
		for c = cell, cell + Jm.toInt(rowW) - 1 do
			map[c] = value
		end
	end
end

-- fillEllipse(level, rect, value), (level, rect, m, value), (level, x, y, w, h, value)
function Painter.fillEllipse(level: any, a: any, b: number, c: number?, d: number?, e: number?)
	if type(a) ~= "table" then
		ellipse(level, a, b, c :: number, d :: number, e :: number)
	elseif c == nil then
		ellipse(level, a.left, a.top, a:width(), a:height(), b)
	else
		local m = b
		ellipse(level, a.left + m, a.top + m, a:width() - m * 2, a:height() - m * 2, c)
	end
end

local function diamond(level: any, x: number, y: number, w: number, h: number, value: number)
	-- we want the end width to be w, and the width will grow by a total of (h-2 - h%2)
	local diamondWidth = w - (h - 2 - h % 2)
	-- but starting width cannot be smaller than 2 on even width, 3 on odd width.
	diamondWidth = math.max(diamondWidth, if w % 2 == 0 then 2 else 3)

	for i = 0, h do
		fillRows(level, x + Jm.idiv(w - diamondWidth, 2), y + i, diamondWidth, h - 2 * i, value)
		diamondWidth += 2
		if diamondWidth > w then
			break
		end
	end
end

-- fillDiamond(level, rect, value), (level, rect, m, value), (level, x, y, w, h, value)
function Painter.fillDiamond(level: any, a: any, b: number, c: number?, d: number?, e: number?)
	if type(a) ~= "table" then
		diamond(level, a, b, c :: number, d :: number, e :: number)
	elseif c == nil then
		diamond(level, a.left, a.top, a:width(), a:height(), b)
	else
		local m = b
		diamond(level, a.left + m, a.top + m, a:width() - m * 2, a:height() - m * 2, c)
	end
end

function Painter.drawInside(level: any, room: any, from: any, n: number, value: number): any
	local Point = J.Point
	local step = Class.make(Point)
	if from.x == room.left then
		step:set(1, 0)
	elseif from.x == room.right then
		step:set(-1, 0)
	elseif from.y == room.top then
		step:set(0, 1)
	elseif from.y == room.bottom then
		step:set(0, -1)
	end

	local p = Class.make(Point, from):offset(step)
	for _ = 0, n - 1 do
		if value ~= -1 then
			Painter.set(level, p, value)
		end
		p:offset(step)
	end
	return p
end

return Painter
