-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/tiles/custom/Carpet.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The three overrideTile overloads are one method told apart by where the level
-- is: (x, y, override) in carpet coordinates, (level, x, y, override) in level coordinates,
-- (tile, level, override) for a level cell. Checked against the compiled original by
-- tests/spec/tiles.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local CustomTilemap = J.CustomTilemap
local Carpet = Class.new("com.shatteredpixel.shatteredpixeldungeon.tiles.custom.Carpet", CustomTilemap)

--TODO currently carpets only have implemented visuals for the dwarven city,
-- and also only support being rectangular in shape

function Carpet:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CARPET

	self.tileOverrides = Class.make(J.SparseArray)
end

Carpet.SKIP = -1
--first 80 tiles are regular carpet and stiching, so we start customs at 80
Carpet.CITY_STATUE = 80
Carpet.CITY_PEDESTAL = 81
Carpet.CITY_ENTRANCE = 82
Carpet.CITY_STATUE_TR = 83
Carpet.CITY_STATUE_BR = 84
Carpet.CITY_STATUE_TL = 85
Carpet.CITY_STATUE_BL = 86
Carpet.CITY_PEDESTAL_TR = 87
Carpet.CITY_PEDESTAL_TL = 88

-- overrideTile(int x, int y, int override): a tile in carpet coordinates, 0,0 is top-left;
-- overrideTile(Level level, int x, int y, int override): a tile in level coords;
-- overrideTile(int tile, Level level, int override): a tile by level map index
function Carpet:overrideTile(a: any, b: any, c: number, d: number?)
	if type(a) == "table" then
		local x, y, override = b - self.tileX, c - self.tileY, d :: number
		self.tileOverrides:put(x + self.tileW * y, override)
	elseif type(b) == "table" then
		local tile, level, override = a, b, c
		-- tile is a level cell, so not negative
		local x = tile % level:width() - self.tileX
		local y = tile // level:width() - self.tileY
		self.tileOverrides:put(x + self.tileW * y, override)
	else
		local x, y, override = a, b, c
		self.tileOverrides:put(x + self.tileW * y, override)
	end
end

function Carpet:create(): any
	local v = CustomTilemap.create(self)
	local tileW, tileH = self.tileW, self.tileH
	local data = J.JArray.new(tileW * tileH, 0)
	-- Dungeon.depth is at least 1
	local regionOfs = 16 * ((J.Dungeon.depth - 1) // 5)
	local i = 0
	for y = 0, tileH - 1 do
		for x = 0, tileW - 1 do
			if self.tileOverrides:containsKey(i) then
				data[i] = self.tileOverrides:get(i)
			else
				data[i] = regionOfs
				if y == 0 then
					data[i] += 1
				end
				if x == tileW - 1 then
					data[i] += 2
				end
				if y == tileH - 1 then
					data[i] += 4
				end
				if x == 0 then
					data[i] += 8
				end
			end
			i += 1
		end
	end
	v:map(data, tileW)
	return v
end

--for now we assume that overrides should give the text/desc of the base tile

function Carpet:name(tileX: number, tileY: number): string?
	local cell = tileX + self.tileW * tileY
	if self.tileOverrides:containsKey(cell) then
		return nil
	end
	return J.Messages.get(self, "name")
end

function Carpet:desc(tileX: number, tileY: number): string?
	local cell = tileX + self.tileW * tileY
	if self.tileOverrides:containsKey(cell) then
		return nil
	end
	return J.Messages.get(self, "desc")
end

Carpet.OVERRIDES_KEYS = "overrides_keys"
Carpet.OVERRIDES_VALUES = "overrides_values"

function Carpet:storeInBundle(bundle: any)
	CustomTilemap.storeInBundle(self, bundle)
	local keys = self.tileOverrides:keyArray()
	local values = J.JArray.new(keys.length, 0)
	for i = 0, keys.length - 1 do
		values[i] = self.tileOverrides:get(keys[i])
	end
	bundle:put(Carpet.OVERRIDES_KEYS, keys)
	bundle:put(Carpet.OVERRIDES_VALUES, values)
end

function Carpet:restoreFromBundle(bundle: any)
	CustomTilemap.restoreFromBundle(self, bundle)
	self.tileOverrides:clear()
	local keys = bundle:getIntArray(Carpet.OVERRIDES_KEYS)
	local values = bundle:getIntArray(Carpet.OVERRIDES_VALUES)
	for i = 0, keys.length - 1 do
		self.tileOverrides:put(keys[i], values[i])
	end
end

return Carpet
