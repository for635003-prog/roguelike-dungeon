-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/LastShopLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Dungeon.newLevel does not make it in v4.0.3 (floor 21 is a HallsLevel); only a
-- save that holds one loads it. Checked against the compiled original by
-- tests/spec/city_boss.spec.luau (whole levels built over seeds).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local RegularLevel = J.RegularLevel
local LastShopLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.LastShopLevel", RegularLevel)

function LastShopLevel:init()
	RegularLevel.init(self)
	self.color1 = 0x4b6636
	self.color2 = 0xf2f2f2
end

function LastShopLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_CITY
end

function LastShopLevel:waterTex(): string?
	return J.Assets.Environment.WATER_CITY
end

function LastShopLevel:build(): boolean
	self.feeling = J.Level.Feeling.CHASM
	if RegularLevel.build(self) then
		local Terrain = J.Terrain
		for i = 0, self:length() - 1 do
			if self.map[i] == Terrain.SECRET_DOOR then
				self.map[i] = Terrain.DOOR
			end
		end

		return true
	else
		return false
	end
end

function LastShopLevel:initRooms(): any
	local rooms = Class.make(J.ArrayList)

	self.roomEntrance = Class.make(J.EntranceRoom)
	rooms:add(self.roomEntrance)
	rooms:add(Class.make(J.ImpShopRoom))
	self.roomExit = Class.make(J.ExitRoom)
	rooms:add(self.roomExit)

	return rooms
end

function LastShopLevel:builder(): any
	return Class.make(J.LineBuilder)
		:setPathVariance(0)
		:setPathLength(1, JArray.of(1))
		:setTunnelLength(JArray.of(0, 0, 1), JArray.of(1))
end

function LastShopLevel:painter(): any
	return Class.make(J.CityPainter):setWater(f32(0.10), 4):setGrass(f32(0.10), 3)
end

function LastShopLevel:createMob(): any
	return nil
end

function LastShopLevel:createMobs() end

function LastShopLevel:addRespawner(): any
	return nil
end

function LastShopLevel:createItems()
	local Random = J.Random
	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		local pos
		repeat
			pos = self:pointToCell(self.roomEntrance:random())
		until pos ~= self:entrance()
		for _, i in bonesItems do
			self:drop(i, pos):setHauntedIfCursed().type = J.Heap.Type.REMAINS
		end
	end
	Random.popGenerator()
end

function LastShopLevel:randomRespawnCell(ch: any): number
	local Actor, Char = J.Actor, J.Char
	local candidates = Class.make(J.ArrayList)
	for _, p in self.roomEntrance:getPoints() do
		local cell = self:pointToCell(p)
		if
			self.passable[cell]
			and Actor.findChar(cell) == nil
			and (not Char.hasProp(ch, Char.Property.LARGE) or self.openSpace[cell])
		then
			candidates:add(cell)
		end
	end

	if candidates:isEmpty() then
		return -1
	else
		return J.Random.element(candidates)
	end
end

function LastShopLevel:tileName(tile: number): string
	local Terrain, Messages, CityLevel = J.Terrain, J.Messages, J.CityLevel
	if tile == Terrain.WATER then
		return Messages.get(CityLevel, "water_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CityLevel, "high_grass_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CityLevel, "region_deco_name")
	else
		return RegularLevel.tileName(self, tile)
	end
end

function LastShopLevel:tileDesc(tile: number): string
	local Terrain, Messages, CityLevel = J.Terrain, J.Messages, J.CityLevel
	if tile == Terrain.ENTRANCE or tile == Terrain.ENTRANCE_SP then
		return Messages.get(CityLevel, "entrance_desc")
	elseif tile == Terrain.EXIT then
		return Messages.get(CityLevel, "exit_desc")
	elseif tile == Terrain.WALL_DECO or tile == Terrain.EMPTY_DECO then
		return Messages.get(CityLevel, "deco_desc")
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return Messages.get(CityLevel, "statue_desc")
	elseif tile == Terrain.BOOKSHELF then
		return Messages.get(CityLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CityLevel, "region_deco_desc")
	else
		return RegularLevel.tileDesc(self, tile)
	end
end

function LastShopLevel:addVisuals(): any
	RegularLevel.addVisuals(self)
	J.CityLevel.addCityVisuals(self, self.visuals)
	return self.visuals
end

function LastShopLevel:addWallVisuals(): any
	RegularLevel.addWallVisuals(self)
	J.CityLevel.addCityWallVisuals(self, self.wallVisuals)
	return self.wallVisuals
end

return LastShopLevel
