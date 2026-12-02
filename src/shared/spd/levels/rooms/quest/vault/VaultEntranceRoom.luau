-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultEntranceRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested QuestEntranceInternal (a CustomTilemap). Checked against the
-- original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local VaultRoom = J.VaultRoom
local CustomTilemap = J.CustomTilemap
local VaultEntranceRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultEntranceRoom", VaultRoom)

function VaultEntranceRoom:paint(level: any)
	local Painter, Terrain, Room, Point = J.Painter, J.Terrain, J.Room, J.Point
	local Dungeon, Random, LevelTransition = J.Dungeon, J.Random, J.LevelTransition
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	local c = self:center()

	Painter.set(level, c.x - 3, c.y - 3, Terrain.WALL)
	Painter.set(level, c.x + 3, c.y - 3, Terrain.WALL)
	Painter.set(level, c.x - 3, c.y + 3, Terrain.WALL)
	Painter.set(level, c.x + 3, c.y + 3, Terrain.WALL)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
		Painter.drawInside(level, self, door, 3, Terrain.EMPTY)
	end

	Painter.set(level, c.x - 2, c.y - 2, Terrain.REGION_DECO)
	Painter.set(level, c.x + 2, c.y - 2, Terrain.REGION_DECO)
	Painter.set(level, c.x - 2, c.y + 2, Terrain.REGION_DECO)
	Painter.set(level, c.x + 2, c.y + 2, Terrain.REGION_DECO)

	Painter.fill(level, left + 2, top + 4, 7, 3, Terrain.CUSTOM_DECO_EMPTY)
	Painter.fill(level, left + 4, top + 2, 3, 7, Terrain.CUSTOM_DECO_EMPTY)

	local carpet = Class.make(J.Carpet)
	carpet:setRect(left + 2, top + 4, 7, 3)
	level.customTiles:add(carpet)

	carpet = Class.make(J.Carpet)
	carpet:setRect(left + 4, top + 2, 3, 7)
	level.customTiles:add(carpet)

	local vis = Class.make(VaultEntranceRoom.QuestEntranceInternal)
	vis:pos(c.x - 1, c.y - 1)
	level.customTiles:add(vis)

	local vis2 = Class.make(J.AmbitiousImpRoom.WallBanners)
	vis2:pos(left + 2, top + 1)
	level.customTerrain:add(vis2)

	local pedestalCandidates = Class.make(J.ArrayList)
	pedestalCandidates:add(Class.make(Point, left + 2, c.y))
	pedestalCandidates:add(Class.make(Point, right - 2, c.y))
	pedestalCandidates:add(Class.make(Point, c.x, top + 2))
	pedestalCandidates:add(Class.make(Point, c.x, bottom - 2))

	local furthest = nil
	local furthestDist = 0
	for _, p in pedestalCandidates do
		local dist = 0
		for _, d in self.connected:values() do
			dist = f32(dist + Point.distance(p, d))
		end
		if furthest == nil or dist > furthestDist then
			furthest = p
			furthestDist = dist
		end
	end

	--disabled pedestals for now, they don't look great with the new carpet
	--Painter.set(level, furthest, Terrain.PEDESTAL);

	local ofs = 0
	if furthest.x == c.x then
		--Painter.fill(level, furthest.x-1, furthest.y, 3, 1, Terrain.PEDESTAL);
		ofs = 1
	else
		--Painter.fill(level, furthest.x, furthest.y-1, 1, 3, Terrain.PEDESTAL);
		ofs = level:width()
	end

	local VaultBeacon, Torch = J.VaultBeacon, J.Torch
	local addTorch = Dungeon.isChallenged(J.Challenges.DARKNESS)
	local cell = level:pointToCell(furthest)
	local roll = Random.Int(3)
	if roll == 0 then
		if addTorch then
			level:drop(Class.make(Torch), cell - ofs)
		end
		level:drop(Class.make(VaultBeacon), cell)
		level:drop(Class.make(VaultBeacon), cell + ofs)
	elseif roll == 1 then
		level:drop(Class.make(VaultBeacon), cell - ofs)
		if addTorch then
			level:drop(Class.make(Torch), cell)
		end
		level:drop(Class.make(VaultBeacon), cell + ofs)
	elseif roll == 2 then
		level:drop(Class.make(VaultBeacon), cell - ofs)
		level:drop(Class.make(VaultBeacon), cell)
		if addTorch then
			level:drop(Class.make(Torch), cell + ofs)
		end
	end

	local entrance
	repeat
		entrance = level:pointToCell(self:center())
	until level:findMob(entrance) == nil

	level.transitions:add(
		Class.make(
			LevelTransition,
			level,
			entrance,
			LevelTransition.Type.BRANCH_ENTRANCE,
			Dungeon.depth,
			0,
			LevelTransition.Type.BRANCH_EXIT
		)
	)
end

function VaultEntranceRoom:isEntrance(): boolean
	return true
end

function VaultEntranceRoom:canConnect(p: any): boolean
	return (p.x > self.left + 1 and p.x < self.right - 1) or (p.y > self.top + 1 and p.y < self.bottom - 1)
end

-- ---------- VaultEntranceRoom.QuestEntranceInternal (public static, a CustomTilemap) ----------

local QuestEntranceInternal = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultEntranceRoom$QuestEntranceInternal",
	CustomTilemap
)
VaultEntranceRoom.QuestEntranceInternal = QuestEntranceInternal

function QuestEntranceInternal:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST

	self.tileW = 3
	self.tileH = 3

	self.TEX_WIDTH = 256
end

function QuestEntranceInternal:create(): any
	local v = CustomTilemap.create(self)
	v:map(self:mapSimpleImage(8, 1, self.TEX_WIDTH), 3)
	return v
end

--TODO final visuals and text for this

function QuestEntranceInternal:name(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "name")
end

function QuestEntranceInternal:desc(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "desc")
end

return VaultEntranceRoom
