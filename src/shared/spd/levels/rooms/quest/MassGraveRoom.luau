-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/MassGraveRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The Wandmaker's corpse dust quest room, with its nested Bones, MassGraveDeco and StatueRaised
-- (CustomTilemaps). The canConnect overloads are canConnectDirection, canConnect (a point) and
-- canConnectRoom, as Room names them (docs/PORTING.md section 9). Checked against the levelgen
-- fixtures and tests/spec/prison_rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local SpecialRoom = J.SpecialRoom
local MassGraveRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MassGraveRoom", SpecialRoom)

function MassGraveRoom:minWidth(): number
	return 11
end
function MassGraveRoom:maxWidth(): number
	return 11
end
function MassGraveRoom:minHeight(): number
	return 10
end
function MassGraveRoom:maxHeight(): number
	return 10
end

function MassGraveRoom:paint(level: any)
	local Painter, Terrain, Random, Generator = J.Painter, J.Terrain, J.Random, J.Generator
	local left, top, right = self.left, self.top, self.right

	local entrance = self:entrance()
	entrance:set(J.Room.Door.Type.BARRICADE)
	level:addItemToSpawn(Class.make(J.PotionOfLiquidFlame))

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.CUSTOM_DECO_EMPTY)

	Painter.fill(level, left + 1, top + 1, 3, 1, Terrain.WALL)
	Painter.fill(level, left + 1, top + 2, 2, 1, Terrain.WALL)
	Painter.fill(level, right - 3, top + 1, 3, 1, Terrain.WALL)
	Painter.fill(level, right - 2, top + 2, 2, 1, Terrain.WALL)
	Painter.set(level, left + 5, top, Terrain.WALL_DECO)

	Painter.set(level, left + 3, top + 2, Terrain.STATUE)
	Painter.set(level, right - 3, top + 2, Terrain.STATUE)

	local b = Class.make(MassGraveRoom.MassGraveDeco)
	b:setRect(left + 1, top, self:width() - 2, self:height() - 1)
	level.customTiles:add(b)

	local statue = Class.make(MassGraveRoom.StatueRaised)
	statue:setRect(left + 3, top + 2, 1, 1)
	level.customTerrain:add(statue)

	statue = Class.make(MassGraveRoom.StatueRaised)
	statue:setRect(right - 3, top + 2, 1, 1)
	level.customTerrain:add(statue)

	--50% 1 skeleton, 50% 2 skeletons
	local i = 0
	while i <= Random.Int(2) do
		local skele = Class.make(J.Skeleton)

		local pos
		local p
		repeat
			p = self:random(1)
			--pull in range for top two rows
			if p.y <= top + 2 then
				p.x = Random.IntRange(left + 4, right - 4)
			end
			pos = level:pointToCell(p)
		until not (p.y > top + 3 or level:findMob(pos) ~= nil)
		skele.pos = pos
		level.mobs:add(skele)
		i += 1
	end

	local items = Class.make(J.ArrayList)
	--100% corpse dust, 2x100% 1 coin, 2x30% coins, 1x60% random item, 1x30% armor
	local Gold = J.Gold
	items:add(Class.make(J.CorpseDust))
	items:add(Class.make(Gold, 1))
	items:add(Class.make(Gold, 1))
	if Random.Float() <= f32(0.3) then
		items:add(Class.make(Gold))
	end
	if Random.Float() <= f32(0.3) then
		items:add(Class.make(Gold))
	end
	if Random.Float() <= f32(0.6) then
		items:add(Generator.random())
	end
	if Random.Float() <= f32(0.3) then
		items:add(Generator.randomArmor())
	end

	local Heap = J.Heap
	for _, item in items do
		local pos
		local p
		repeat
			p = self:random(1)
			--pull in range for top two rows
			if p.y <= top + 2 then
				p.x = Random.IntRange(left + 4, right - 4)
			end
			pos = level:pointToCell(p)
		until not (p.y > top + 5 or level.heaps:get(pos) ~= nil)
		local h = level:drop(item, pos)
		h:setHauntedIfCursed()
		h.type = Heap.Type.SKELETON
	end
end

function MassGraveRoom:canConnectDirection(direction: number): boolean
	return SpecialRoom.canConnectDirection(self, direction) and direction == J.Room.BOTTOM
end

function MassGraveRoom:canConnect(p: any): boolean
	return math.abs(p.x - self:center().x) <= 2
end

function MassGraveRoom:canConnectRoom(r: any): boolean
	if r:isEntrance() then
		return false
	end

	--must have at least 3 rooms between it and the entrance room
	for _, r1 in r.connected:keySet() do
		if r1:isEntrance() then
			return false
		end
		for _, r2 in r1.connected:keySet() do
			if r2:isEntrance() then
				return false
			end
			for _, r3 in r2.connected:keySet() do
				if r3:isEntrance() then
					return false
				end
			end
		end
	end

	return SpecialRoom.canConnectRoom(self, r)
end

local CustomTilemap = J.CustomTilemap
local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MassGraveRoom$"

-- ---------- MassGraveRoom.Bones (public static, for pre-v4.0 saves) ----------

local Bones = Class.new(PREFIX .. "Bones", CustomTilemap)
MassGraveRoom.Bones = Bones

local WALL_OVERLAP = 3
local FLOOR = 7

function Bones:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_QUEST
end

function Bones:create(): any
	local v = CustomTilemap.create(self)
	local data = JArray.new(self.tileW * self.tileH, 0)
	for i = 0, data.length - 1 do
		if i < self.tileW then
			data[i] = WALL_OVERLAP
		else
			data[i] = FLOOR
		end
	end
	v:map(data, self.tileW)
	return v
end

function Bones:image(tileX: number, tileY: number): any
	if tileY == 0 then
		return nil
	else
		return CustomTilemap.image(self, tileX, tileY)
	end
end

function Bones:name(_tileX: number, _tileY: number): string?
	return J.Messages.get(MassGraveRoom.MassGraveDeco, "name")
end

function Bones:desc(_tileX: number, _tileY: number): string?
	return J.Messages.get(MassGraveRoom.MassGraveDeco, "desc")
end

-- ---------- MassGraveRoom.MassGraveDeco (public static) ----------

local MassGraveDeco = Class.new(PREFIX .. "MassGraveDeco", CustomTilemap)
MassGraveRoom.MassGraveDeco = MassGraveDeco

function MassGraveDeco:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_QUEST

	self.tileW = 9
	self.tileH = 9
end

-- private static byte[] render
-- stylua: ignore
local render = JArray.of(
	0, 0, 0, 1, 1, 1, 0, 0, 0,
	0, 0, 1, 1, 1, 1, 1, 0, 0,
	1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 0, 0, 0, 1, 1, 1,
	1, 1, 0, 0, 0, 0, 0, 1, 1
)

function MassGraveDeco:create(): any
	local v = CustomTilemap.create(self)
	local data = self:mapSimpleImage(5, 0, 256)
	for i = 0, data.length - 1 do
		if render[i] == 0 then
			data[i] = -1
		end
	end
	v:map(data, self.tileW)
	return v
end

function MassGraveDeco:name(tileX: number, tileY: number): string?
	if render[tileX + tileY * self.tileH] == 1 then
		return J.Messages.get(self, "name")
	else
		return CustomTilemap.name(self, tileX, tileY)
	end
end

function MassGraveDeco:desc(tileX: number, tileY: number): string?
	if render[tileX + tileY * self.tileH] == 1 then
		return J.Messages.get(self, "desc")
	else
		return CustomTilemap.desc(self, tileX, tileY)
	end
end

-- ---------- MassGraveRoom.StatueRaised (public static) ----------

local StatueRaised = Class.new(PREFIX .. "StatueRaised", CustomTilemap)
MassGraveRoom.StatueRaised = StatueRaised

function StatueRaised:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_QUEST
end

function StatueRaised:create(): any
	local v = CustomTilemap.create(self)
	local data = JArray.new(self.tileW * self.tileH, 0)
	JArray.fill(data, 4) --constant for statues in tilesheet
	v:map(data, self.tileW)
	return v
end

return MassGraveRoom
