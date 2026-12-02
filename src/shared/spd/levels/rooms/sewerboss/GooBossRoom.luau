-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/GooBossRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: always large, which of the four arenas, no merging, the Goo nest and the nested
-- GooNest. GooNest extends CustomTilemap (tiles): GooBossRoom.gooNest() makes it as this module
-- loads (docs/PORTING.md section 9); making one draws nothing. Checked against the compiled
-- original by tests/spec/rooms.spec.luau (layout), tests/spec/room_paint_secret_boss.spec.luau
-- (paint) and tests/spec/tiles.spec.luau (create()).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local GooBossRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.GooBossRoom", StandardRoom)

function GooBossRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function GooBossRoom.randomGooRoom(): any
	local r = J.Random.Int(4)
	if r == 1 then
		return Class.make(J.WalledGooRoom)
	elseif r == 2 then
		return Class.make(J.ThinPillarsGooRoom)
	elseif r == 3 then
		return Class.make(J.ThickPillarsGooRoom)
	else -- case 0, and the default
		return Class.make(J.DiamondGooRoom)
	end
end

function GooBossRoom:canMerge(_l: any, _other: any, _p: any, _mergeTerrain: number): boolean
	return false
end

-- protected void setupGooNest(Level level)
function GooBossRoom:setupGooNest(level: any)
	local GooNest = GooBossRoom.gooNest()
	if GooNest == nil then
		return
	end
	local nest = Class.make(GooNest)
	nest:setRect(
		self.left + self:width() // 2 - 2,
		self.top + self:height() // 2 - 2,
		4 + self:width() % 2,
		4 + self:height() % 2
	)

	level.customTiles:add(nest)
end

-- public static class GooNest extends CustomTilemap, made on first use
function GooBossRoom.gooNest(): any
	if rawget(GooBossRoom, "GooNest") ~= nil then
		return GooBossRoom.GooNest
	end

	local CustomTilemap = J.CustomTilemap
	local GooNest =
		Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.GooBossRoom$GooNest", CustomTilemap)

	function GooNest:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.SEWER_BOSS
	end

	function GooNest:create(): any
		local v = CustomTilemap.create(self)
		local tileW, tileH = self.tileW, self.tileH
		local data = JArray.new(tileW * tileH, 0)
		for x = 0, tileW - 1 do
			for y = 0, tileH - 1 do
				--corners
				if (x == 0 or x == tileW - 1) and (y == 0 or y == tileH - 1) then
					data[x + tileW * y] = -1

				--adjacent to corners
				elseif (x == 1 and y == 0) or (x == 0 and y == 1) then
					data[x + tileW * y] = 0
				elseif (x == tileW - 2 and y == 0) or (x == tileW - 1 and y == 1) then
					data[x + tileW * y] = 1
				elseif (x == 1 and y == tileH - 1) or (x == 0 and y == tileH - 2) then
					data[x + tileW * y] = 2
				elseif (x == tileW - 2 and y == tileH - 1) or (x == tileW - 1 and y == tileH - 2) then
					data[x + tileW * y] = 3

				--sides
				elseif x == 0 then
					data[x + tileW * y] = 4
				elseif y == 0 then
					data[x + tileW * y] = 5
				elseif x == tileW - 1 then
					data[x + tileW * y] = 6
				elseif y == tileH - 1 then
					data[x + tileW * y] = 7

				--inside
				else
					data[x + tileW * y] = 8
				end
			end
		end
		v:map(data, tileW)
		return v
	end

	function GooNest:image(_tileX: number, _tileY: number): any
		return nil
	end

	GooBossRoom.GooNest = GooNest
	return GooNest
end

-- GooNest is made as the module loads, as a static nested class
-- always exists in Java, so that Class.byName revives a saved tile
GooBossRoom.gooNest()

return GooBossRoom
