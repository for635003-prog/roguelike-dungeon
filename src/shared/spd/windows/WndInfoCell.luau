-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoCell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndInfoCell = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoCell", Window)

local GAP = 2

local WIDTH = 120

-- the custom tile over a cell, first among the custom tiles, then the custom terrain (the loops
-- the original writes out three times)
local function customTileAt(level: any, x: number, y: number): any
	local customTile = nil
	for _, i in level.customTiles do
		if (x >= i.tileX and x < i.tileX + i.tileW) and (y >= i.tileY and y < i.tileY + i.tileH) then
			if i:image(x - i.tileX, y - i.tileY) ~= nil then
				customTile = i
			end
		end
	end
	if customTile == nil then
		for _, i in level.customTerrain do
			if (x >= i.tileX and x < i.tileX + i.tileW) and (y >= i.tileY and y < i.tileY + i.tileH) then
				if i:image(x - i.tileX, y - i.tileY) ~= nil then
					customTile = i
				end
			end
		end
	end
	return customTile
end

function WndInfoCell.cellImage(cell: number): any
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local level = Dungeon.level
	local tile = level.map[cell]
	if level.water[cell] then
		tile = Terrain.WATER
	elseif level.pit[cell] then
		tile = Terrain.CHASM
	end

	local x = cell % level:width()
	local y = cell // level:width()
	local customImage = nil
	local customTile = customTileAt(level, x, y)
	if customTile ~= nil then
		customImage = customTile:image(x - customTile.tileX, y - customTile.tileY)
	end

	if customImage ~= nil then
		return customImage
	else
		if tile == Terrain.WATER then
			local DungeonTilemap = J.DungeonTilemap
			local water = Class.make(J.Image, level:waterTex())
			water:frame(0, 0, DungeonTilemap.SIZE, DungeonTilemap.SIZE)
			return water
		else
			return J.DungeonTerrainTilemap.tile(cell, tile)
		end
	end
end

function WndInfoCell.cellName(cell: number): string
	local level = J.Dungeon.level
	local x = cell % level:width()
	local y = cell // level:width()
	local customTile = customTileAt(level, x, y)
	if customTile ~= nil then
		x -= customTile.tileX
		y -= customTile.tileY
	end

	if customTile ~= nil and customTile:name(x, y) ~= nil then
		return customTile:name(x, y)
	else
		return level:tileName(level.map[cell])
	end
end

function WndInfoCell:init(cell: number)
	Window.init(self)

	local Dungeon, PixelScene, Messages = J.Dungeon, J.PixelScene, J.Messages
	local level = Dungeon.level

	local x = cell % level:width()
	local y = cell // level:width()
	local customTile = customTileAt(level, x, y)
	if customTile ~= nil then
		x -= customTile.tileX
		y -= customTile.tileY
	end

	local desc = ""

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(WndInfoCell.cellImage(cell))
	titlebar:label(WndInfoCell.cellName(cell))

	if customTile ~= nil then
		local customDesc = customTile:desc(x, y)
		if customDesc ~= nil then
			desc ..= customDesc
		else
			desc ..= level:tileDesc(level.map[cell])
		end
	else
		desc ..= level:tileDesc(level.map[cell])
	end
	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	local info = PixelScene.renderTextBlock(6)
	self:add(info)

	for _, blob in level.blobs:values() do
		if
			(level.heroFOV[cell] or blob.alwaysVisible)
			and blob.volume > 0
			and blob.cur[cell] > 0
			and blob:tileDesc() ~= nil
		then
			if #desc > 0 then
				desc ..= "\n\n"
			end
			desc ..= blob:tileDesc()
		end
	end

	info:text(if #desc == 0 then Messages.get(self, "nothing") else desc)
	info:maxWidth(WIDTH)
	info:setPos(titlebar:left(), Jm.f32(titlebar:bottom() + 2 * GAP))

	self:resize(WIDTH, Jm.toInt(info:bottom()) + 2)
end

return WndInfoCell
