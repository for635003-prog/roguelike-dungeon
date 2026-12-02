-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Compass.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Compass = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Compass", Image)

local RAD_2_G = f32(180 / f32(3.1415926))
local RADIUS = 12

function Compass:init(cell: number)
	Image.init(self)
	self.lastScroll = Class.make(J.PointF)

	local Icons = J.Icons
	self:copy(Icons.get(Icons.COMPASS))
	self.origin:set(self._width / 2, RADIUS)

	self.cell = cell
	self.cellCenter = J.DungeonTilemap.tileCenterToWorld(cell)
	self.visible = false
end

function Compass:update()
	Image.update(self)

	local Dungeon = J.Dungeon
	local cell = self.cell
	if cell < 0 or cell >= Dungeon.level:length() then
		self.visible = false
		return
	end

	self.visible = Dungeon.level.visited[cell] or Dungeon.level.mapped[cell]

	if self.visible then
		local Camera = J.Camera
		local scroll = Camera.main.scroll
		if not scroll:equals(self.lastScroll) then
			self.lastScroll:set(scroll)
			local center = Camera.main:center():offset(scroll)
			local cellCenter = self.cellCenter
			self.angle = f32(f32(math.atan2(cellCenter.x - center.x, center.y - cellCenter.y)) * RAD_2_G)
		end
	end
end

return Compass
