-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/AmbitiousImpRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested QuestEntrance, WallBanners and EntranceBarrier (CustomTilemaps,
-- AmbitiousImpRoom.QuestEntrance and so on). EntranceBarrier's anonymous Tilemap is a Tilemap with
-- its update and updateMapCell assigned (docs/PORTING.md section 3). Their final int fields
-- (TEX_WIDTH, the banner tiles) are module constants. Checked on whole floors against the full
-- dumps of tools/oracle/levelgen by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SpecialRoom = J.SpecialRoom
local AmbitiousImpRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.AmbitiousImpRoom", SpecialRoom)

function AmbitiousImpRoom:maxWidth(): number
	return 9
end

function AmbitiousImpRoom:minWidth(): number
	return 9
end

function AmbitiousImpRoom:maxHeight(): number
	return 9
end

function AmbitiousImpRoom:minHeight(): number
	return 9
end

function AmbitiousImpRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	local Dungeon, LevelTransition = J.Dungeon, J.LevelTransition

	Painter.fill(level, self, Terrain.WALL_DECO)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()

	Painter.set(level, c.x - 2, c.y - 2, Terrain.REGION_DECO)
	Painter.set(level, c.x + 2, c.y - 2, Terrain.REGION_DECO)
	Painter.set(level, c.x - 2, c.y + 2, Terrain.REGION_DECO)
	Painter.set(level, c.x + 2, c.y + 2, Terrain.REGION_DECO)

	Painter.set(level, c.x - 3, c.y - 3, Terrain.WALL_DECO)
	Painter.set(level, c.x + 3, c.y - 3, Terrain.WALL_DECO)
	Painter.set(level, c.x - 3, c.y + 3, Terrain.WALL_DECO)
	Painter.set(level, c.x + 3, c.y + 3, Terrain.WALL_DECO)

	local entrance = self:entrance()
	local npc = Class.make(J.Imp)
	npc.pos = level:pointToCell(c)

	if entrance.x == self.left or entrance.x == self.right then
		npc.pos += Random.IntRange(-1, 1) * level:width()
		npc.pos += if entrance.x == self.left then -2 else 2
	elseif entrance.y == self.top or entrance.y == self.bottom then
		npc.pos += Random.IntRange(-1, 1)
		npc.pos += level:width() * (if entrance.y == self.top then -2 else 2)
	end
	level.mobs:add(npc)

	Painter.drawInside(level, self, entrance, 1, Terrain.EMPTY)
	entrance:set(J.Room.Door.Type.REGULAR)

	Painter.fill(level, self.left + 1, self.top + 3, 7, 3, Terrain.CUSTOM_DECO_EMPTY)
	Painter.fill(level, self.left + 3, self.top + 1, 3, 7, Terrain.CUSTOM_DECO_EMPTY)

	local Carpet = J.Carpet
	local carpet = Class.make(Carpet)
	carpet:setRect(self.left + 1, self.top + 3, 7, 3)
	level.customTiles:add(carpet)

	carpet = Class.make(Carpet)
	carpet:setRect(self.left + 3, self.top + 1, 3, 7)
	level.customTiles:add(carpet)

	local vis = Class.make(AmbitiousImpRoom.QuestEntrance)
	vis:pos(c.x - 2, c.y - 2)
	level.customTiles:add(vis)

	local vis2 = Class.make(AmbitiousImpRoom.EntranceBarrier)
	vis2:pos(c.x - 1, c.y - 1)
	level.customTiles:add(vis2)

	local vis3 = Class.make(AmbitiousImpRoom.WallBanners)
	vis3:pos(self.left + 1, self.top)
	level.customTerrain:add(vis3)

	local entrancePos = level:pointToCell(c)

	level.transitions:add(
		Class.make(
			LevelTransition,
			level,
			entrancePos,
			LevelTransition.Type.BRANCH_EXIT,
			Dungeon.depth,
			Dungeon.branch + 1,
			LevelTransition.Type.BRANCH_ENTRANCE
		)
	)
	Painter.set(level, entrancePos, Terrain.EXIT)
end

function AmbitiousImpRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false
end

function AmbitiousImpRoom:canPlaceItem(_p: any, _l: any): boolean
	return false
end

function AmbitiousImpRoom:canPlaceTrap(_p: any): boolean
	return false
end

function AmbitiousImpRoom:canPlaceGrass(p: any): boolean
	return J.Point.distance(p, self:center()) >= 5
end

function AmbitiousImpRoom:canPlaceWater(p: any): boolean
	return J.Point.distance(p, self:center()) >= 5
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.AmbitiousImpRoom$"
local TEX_WIDTH = 256

local CustomTilemap = J.CustomTilemap

-- ---------- AmbitiousImpRoom.QuestEntrance (public static, a CustomTilemap) ----------

local QuestEntrance = Class.new(PREFIX .. "QuestEntrance", CustomTilemap)
AmbitiousImpRoom.QuestEntrance = QuestEntrance

function QuestEntrance:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST

	self.tileW = 5
	self.tileH = 5
end

function QuestEntrance:create(): any
	local v = CustomTilemap.create(self)
	v:map(self:mapSimpleImage(0, 0, TEX_WIDTH), 5)
	return v
end

function QuestEntrance:name(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "name")
end

function QuestEntrance:desc(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "desc")
end

function QuestEntrance:image(tileX: number, tileY: number): any
	--no custom image-msg for corner tiles
	if (tileX == 0 or tileX == self.tileW - 1) and (tileY == 0 or tileY == self.tileH - 1) then
		return nil
	else
		return CustomTilemap.image(self, tileX, tileY)
	end
end

-- ---------- AmbitiousImpRoom.WallBanners (public static, a CustomTilemap) ----------

local WallBanners = Class.new(PREFIX .. "WallBanners", CustomTilemap)
AmbitiousImpRoom.WallBanners = WallBanners

local BANNER_1 = 80
local BANNER__BOTTOM = 82

function WallBanners:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST

	self.tileW = 7
	self.tileH = 3
end

function WallBanners:create(): any
	local Dungeon, Random, Terrain = J.Dungeon, J.Random, J.Terrain
	local v = CustomTilemap.create(self)
	local tileW = self.tileW
	local data = JArray.new(tileW * self.tileH, 0)
	--up to five banners, which we place unless there's a door
	local level = Dungeon.level
	local cell = self.tileX + level:width() * self.tileY

	if not level.passable[cell + 1] then
		data[1] = BANNER_1 + Random.Int(2)
		data[1 + tileW] = BANNER__BOTTOM
	end

	if not level.passable[cell + 3] then
		data[3] = BANNER_1 + Random.Int(2)
		if level.map[cell + 3 + level:width()] ~= Terrain.PEDESTAL then
			data[3 + tileW] = BANNER__BOTTOM
		end
	end

	if not level.passable[cell + 5] then
		data[5] = BANNER_1 + Random.Int(2)
		data[5 + tileW] = BANNER__BOTTOM
	end

	cell += level:width()

	if not level.passable[cell] then
		data[7] = BANNER_1 + Random.Int(2)
		data[7 + tileW] = BANNER__BOTTOM
	end

	if not level.passable[cell + 6] then
		data[13] = BANNER_1 + Random.Int(2)
		data[13 + tileW] = BANNER__BOTTOM
	end

	v:map(data, tileW)
	return v
end

function WallBanners:image(_tileX: number, _tileY: number): any
	return nil
end

-- ---------- AmbitiousImpRoom.EntranceBarrier (public static, a CustomTilemap) ----------

local EntranceBarrier = Class.new(PREFIX .. "EntranceBarrier", CustomTilemap)
AmbitiousImpRoom.EntranceBarrier = EntranceBarrier

function EntranceBarrier:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST

	self.tileW = 3
	self.tileH = 3
end

function EntranceBarrier:create(): any
	local Tilemap = J.Tilemap
	local SIZE = CustomTilemap.SIZE
	--largely a copy of super method, so that we can change alpha on update
	if self.vis ~= nil and self.vis.alive then
		self.vis:killAndErase()
	end
	local vis = Class.make(Tilemap, self.texture, Class.make(J.TextureFilm, self.texture, SIZE, SIZE))
	vis.update = function(v: any)
		v:alpha(J.Jm.f32(0.3 + J.Jm.f32(0.3 * J.Jm.f32(math.sin(J.Game.timeTotal)))))
		Tilemap.update(v)
	end
	vis.updateMapCell = function(_v: any, _cell: number)
		--do nothing, never updates
	end
	self.vis = vis
	vis.x = self.tileX * SIZE
	vis.y = self.tileY * SIZE
	vis:map(self:mapSimpleImage(5, 1, TEX_WIDTH), 3)
	return vis
end

function EntranceBarrier:image(_tileX: number, _tileY: number): any
	return nil
end

return AmbitiousImpRoom
