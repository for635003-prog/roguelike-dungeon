-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/connection/RingTunnelRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes; paint() with its cached connection space. Checked
-- against the compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TunnelRoom = J.TunnelRoom
local RingTunnelRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.connection.RingTunnelRoom", TunnelRoom)

function RingTunnelRoom:minWidth(): number
	return math.max(5, TunnelRoom.minWidth(self))
end

function RingTunnelRoom:minHeight(): number
	return math.max(5, TunnelRoom.minHeight(self))
end

function RingTunnelRoom:init()
	TunnelRoom.init(self)
	--caches the value so multiple calls will always return the same.
	self.connSpace = nil :: any
end

function RingTunnelRoom:paint(level: any)
	TunnelRoom.paint(self, level)

	local Painter = J.Painter
	local floor = level:tunnelTile()

	local ring = self:getConnectionSpace()

	Painter.fill(level, ring.left, ring.top, 3, 3, floor)
	Painter.fill(level, ring.left + 1, ring.top + 1, 1, 1, J.Terrain.WALL)
end

function RingTunnelRoom:getConnectionSpace(): any
	if self.connSpace == nil then
		local GameMath, toInt = J.GameMath, J.Jm.toInt
		local c = self:getDoorCenter()

		c.x = toInt(GameMath.gate(self.left + 2, c.x, self.right - 2))
		c.y = toInt(GameMath.gate(self.top + 2, c.y, self.bottom - 2))

		self.connSpace = Class.make(J.Rect, c.x - 1, c.y - 1, c.x + 1, c.y + 1)
	end

	return self.connSpace
end

return RingTunnelRoom
