-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultFinalRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested MarkerTiles, FinalRoomDoor, FinalRoomDoorOverhang and
-- VaultTreasure (CustomTilemaps). canConnect(Room) is canConnectRoom (Room's naming,
-- docs/PORTING.md section 9). treasureSpots.remove(3) is the index overload (removeAt), as
-- Java's remove(int) on a List<Integer>; Random.shuffle(List) is Random.shuffleList. Checked against
-- the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SpecialRoom = J.SpecialRoom
local CustomTilemap = J.CustomTilemap
local VaultFinalRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultFinalRoom", SpecialRoom)

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultFinalRoom$"

function VaultFinalRoom:init()
	SpecialRoom.init(self)
	self.entryDoor = nil :: any
	self.lockedDoor = nil :: any

	self.warnState = 0
	self.lockTriggered = false
end

function VaultFinalRoom:minWidth(): number
	return 21
end

function VaultFinalRoom:maxWidth(): number
	return 21
end

function VaultFinalRoom:minHeight(): number
	return 21
end

function VaultFinalRoom:maxHeight(): number
	return 21
end

function VaultFinalRoom:isExit(): boolean
	return true
end

function VaultFinalRoom:canConnect(p: any): boolean
	return (math.abs(p.x - self:center().x) <= 5 or math.abs(p.y - self:center().y) <= 5)
end

function VaultFinalRoom:canConnectRoom(r: any): boolean
	if r:isEntrance() then
		return false
	end

	--must have at least 3 rooms between it and the entrance room
	for r1 in r.connected do
		if r1:isEntrance() then
			return false
		end
		for r2 in r1.connected do
			if r2:isEntrance() then
				return false
			end
			for r3 in r2.connected do
				if r3:isEntrance() then
					return false
				end
			end
		end
	end

	return SpecialRoom.canConnectRoom(self, r)
end

function VaultFinalRoom:canPlaceGrass(_p: any): boolean
	return false
end

function VaultFinalRoom:canPlaceWater(_p: any): boolean
	return false
end

function VaultFinalRoom:canPlaceItem(_p: any, _l: any): boolean
	return false
end

function VaultFinalRoom:paint(level: any)
	local Painter, Terrain, Room, Point, Random = J.Painter, J.Terrain, J.Room, J.Point, J.Random
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)
	Painter.fillEllipse(level, self, 5, Terrain.EMPTY_SP)

	local c = self:center()

	local marker = Class.make(VaultFinalRoom.MarkerTiles)
	marker:pos(c.x - 4, c.y - 4)
	level.customTiles:add(marker)

	local entrance = self:entrance()
	entrance:set(Room.Door.Type.REGULAR)
	local entry = Class.make(J.EmptyRoom)
	local treasure = Class.make(J.EmptyRoom)
	if entrance.x == left then
		entry:set(left + 1, top + 5, left + 3, bottom - 5)
		self.entryDoor = Class.make(Point, left + 4, c.y)
		treasure:set(right - 3, top + 3, right - 1, bottom - 3)
		self.lockedDoor = Class.make(Point, right - 4, c.y)
	elseif entrance.x == right then
		treasure:set(left + 1, top + 3, left + 3, bottom - 3)
		self.lockedDoor = Class.make(Point, left + 4, c.y)
		entry:set(right - 3, top + 5, right - 1, bottom - 5)
		self.entryDoor = Class.make(Point, right - 4, c.y)
	elseif entrance.y == top then
		entry:set(left + 5, top + 1, right - 5, top + 3)
		self.entryDoor = Class.make(Point, c.x, top + 4)
		treasure:set(left + 3, bottom - 3, right - 3, bottom - 1)
		self.lockedDoor = Class.make(Point, c.x, bottom - 4)
	else
		treasure:set(left + 3, top + 1, right - 3, top + 3)
		self.lockedDoor = Class.make(Point, c.x, top + 4)
		entry:set(left + 5, bottom - 3, right - 5, bottom - 1)
		self.entryDoor = Class.make(Point, c.x, bottom - 4)
	end

	Painter.set(level, self.entryDoor, Terrain.DOOR)
	Painter.set(level, self.lockedDoor, Terrain.LOCKED_DOOR)
	Painter.fill(level, entry, Terrain.CUSTOM_DECO_EMPTY)

	local Carpet = J.Carpet
	local carpet = Class.make(Carpet)
	carpet:setRect(entry.left, entry.top, entry:width(), entry:height())
	level.customTiles:add(carpet)

	local treasureSpots = Class.make(J.ArrayList)

	if entry:width() > entry:height() then
		for _, dx in { 1, 3, 7, 9 } do
			Painter.set(level, entry.left + dx, entry.top + 1, Terrain.REGION_DECO)
			carpet:overrideTile(level, entry.left + dx, entry.top + 1, Carpet.CITY_PEDESTAL)
		end

		for _, dx in { 1, 3, 5, 7, 9, 11, 13 } do
			treasureSpots:add(treasure.left + dx + (treasure.top + 1) * w)
		end
	else
		for _, dy in { 1, 3, 7, 9 } do
			Painter.set(level, entry.left + 1, entry.top + dy, Terrain.REGION_DECO)
			carpet:overrideTile(level, entry.left + 1, entry.top + dy, Carpet.CITY_PEDESTAL)
		end

		for _, dy in { 1, 3, 5, 7, 9, 11, 13 } do
			treasureSpots:add(treasure.left + 1 + (treasure.top + dy) * w)
		end
	end

	Painter.fill(level, treasure, Terrain.EMPTY_SP)

	for _, cell in treasureSpots do
		Painter.set(level, cell, Terrain.PEDESTAL)
	end

	--always place imp statue in the center
	level:drop(Class.make(J.ImpStatue), treasureSpots:removeAt(3))

	Random.shuffleList(treasureSpots)

	local Quest = J.Imp.Quest
	for _, i in Quest.rewardOptions do
		level:drop(i, treasureSpots:removeAt(0))
	end
	Quest.rewardOptions:clear()

	local vis = Class.make(VaultFinalRoom.VaultTreasure)
	vis:setRect(treasure.left, treasure.top - 1, treasure:width(), treasure:height() + 1)
	level.customTiles:add(vis)

	local doorVis = Class.make(VaultFinalRoom.FinalRoomDoor)
	doorVis:pos(self.entryDoor.x, self.entryDoor.y)
	level.customTiles:add(doorVis)

	doorVis = Class.make(VaultFinalRoom.FinalRoomDoor)
	doorVis:pos(self.lockedDoor.x, self.lockedDoor.y)
	level.customTiles:add(doorVis)

	local doorOver = Class.make(VaultFinalRoom.FinalRoomDoorOverhang)
	doorOver:pos(self.entryDoor.x, self.entryDoor.y - 1)
	level.customWalls:add(doorOver)

	doorOver = Class.make(VaultFinalRoom.FinalRoomDoorOverhang)
	doorOver:pos(self.lockedDoor.x, self.lockedDoor.y - 1)
	level.customWalls:add(doorOver)
end

function VaultFinalRoom:processHeroStep(hero: any)
	local Dungeon, Actor, Random, PathFinder = J.Dungeon, J.Actor, J.Random, J.PathFinder
	local GameScene, Level, Terrain = J.GameScene, J.Level, J.Terrain
	local Messages, Quest = J.Messages, J.Imp.Quest
	if not self.lockTriggered then
		local heroPos = Dungeon.level:cellToPoint(hero.pos)
		local distance = math.max(math.abs(heroPos.x - self.lockedDoor.x), math.abs(heroPos.y - self.lockedDoor.y))
		--clear warned state if hero leaves
		if distance <= 3 then
			local bossPoss = Dungeon.level:pointToCell(self:center())
			--if something is occupying the space, try to move the boss adjacent cell
			if Actor.findChar(bossPoss) ~= nil then
				local candidates = Class.make(J.ArrayList)
				for _, i in PathFinder.NEIGHBOURS8 do
					if Actor.findChar(bossPoss + i) == nil then
						candidates:add(bossPoss + i)
					end
				end

				if not candidates:isEmpty() then
					bossPoss = Random.element(candidates)
				--if there are no adjacent cells, wait and do nothing
				else
					return
				end
			end

			Level.set(Dungeon.level:pointToCell(self.entryDoor), Terrain.LOCKED_DOOR)
			GameScene.updateMap(Dungeon.level:pointToCell(self.entryDoor))
			local boss = Class.make(J.VaultBossElemental)
			boss.pos = bossPoss
			GameScene.add(boss, 1)
			--we add a 1 turn delay, but compute FOV to prevent an opening surprise attack
			boss.fieldOfView = JArray.new(Dungeon.level:length(), false)
			Dungeon.level:updateFieldOfView(boss, boss.fieldOfView)
			boss:aggro(Dungeon.hero)
			boss.sprite:turnTo(boss.pos, Dungeon.hero.pos)
			boss:setElementalForm(boss:curForm()) --re-assert default form for particle fx
			Dungeon.level:seal()
			Level.set(Dungeon.level:pointToCell(self.entryDoor), Terrain.LOCKED_DOOR)
			GameScene.updateMap(Dungeon.level:pointToCell(self.entryDoor))
			GameScene.updateMap(Dungeon.level:pointToCell(self.lockedDoor)) --to update custom visual
			self.lockTriggered = true
		elseif distance == 4 and self.warnState < 2 then
			J.GLog.n(Messages.get(VaultFinalRoom, "final_warning"))
			J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
			hero:interrupt()
			self.warnState = 2
		elseif distance >= 5 and self.warnState == 2 then
			self.warnState = 1
		elseif distance <= 10 and self.warnState < 1 then
			hero:interrupt()
			J.ShatteredPixelDungeon.runOnRenderThread(function()
				--we check to ensure the hero has at least a T2 each of:
				-- melee weapon, thrown weapon, armor, and wand

				local prepCriteria = JArray.new(4, false)
				for _, i in Dungeon.hero.belongings do
					--+2 or higher items means they're T2 or T3 vault loot
					if i:level() >= 2 then
						if Class.isA(i, J.MagesStaff) then
							if i:wandClass() ~= nil then
								prepCriteria[2] = true
							end
						elseif Class.isA(i, J.MeleeWeapon) then
							prepCriteria[0] = true
						elseif Class.isA(i, J.MissileWeapon) then
							prepCriteria[1] = true
						elseif Class.isA(i, J.Armor) then
							prepCriteria[2] = true
						elseif Class.isA(i, J.Wand) then
							prepCriteria[3] = true
						end
					end
				end

				local prepared = true
				for _, b in prepCriteria do
					prepared = prepared and b
				end

				if not Quest.mirrorUsed then
					prepared = false
				end

				--if they don't, they are likely unprepared, and get a warning
				local key = if prepared then "imp_warning_prepared" else "imp_warning_unprepared"
				GameScene.show(
					Class.make(
						J.WndTitledMessage,
						Class.make(J.ImpSprite),
						Messages.titleCase(Messages.get(J.Imp, "name")),
						Messages.get(VaultFinalRoom, key)
					)
				)
			end)
			self.warnState = 1
		elseif distance > 12 then
			self.warnState = 0
		end
	end
end

function VaultFinalRoom:elementalWasSummoned(): boolean
	return self.lockTriggered
end

function VaultFinalRoom:unlock()
	local Dungeon, GameScene, Level, Terrain = J.Dungeon, J.GameScene, J.Level, J.Terrain
	Level.set(Dungeon.level:pointToCell(self.entryDoor), Terrain.DOOR)
	GameScene.updateMap(Dungeon.level:pointToCell(self.entryDoor))
	Level.set(Dungeon.level:pointToCell(self.lockedDoor), Terrain.DOOR)
	GameScene.updateMap(Dungeon.level:pointToCell(self.lockedDoor))
	for _, h in Dungeon.level.heaps:valueList() do
		local i = h:peek()
		--only final treasure rings don't have level known
		if Class.isA(i, J.Ring) and not i.levelKnown then
			i:identify(false)
		end
	end
end

local ENTRY_DOOR_X = "entry_door_x"
local ENTRY_DOOR_Y = "entry_door_y"
local LOCKED_DOOR_X = "locked_door_x"
local LOCKED_DOOR_Y = "locked_door_y"
local WARN_STATE = "warn_state"
local LOCK_TRIGGERED = "lock_triggered"

function VaultFinalRoom:storeInBundle(bundle: any)
	SpecialRoom.storeInBundle(self, bundle)

	bundle:put(ENTRY_DOOR_X, self.entryDoor.x)
	bundle:put(ENTRY_DOOR_Y, self.entryDoor.y)

	bundle:put(LOCKED_DOOR_X, self.lockedDoor.x)
	bundle:put(LOCKED_DOOR_Y, self.lockedDoor.y)

	bundle:put(WARN_STATE, self.warnState)
	bundle:put(LOCK_TRIGGERED, self.lockTriggered)
end

function VaultFinalRoom:restoreFromBundle(bundle: any)
	SpecialRoom.restoreFromBundle(self, bundle)

	self.entryDoor = Class.make(J.Point)
	self.entryDoor.x = bundle:getInt(ENTRY_DOOR_X)
	self.entryDoor.y = bundle:getInt(ENTRY_DOOR_Y)

	self.lockedDoor = Class.make(J.Point)
	self.lockedDoor.x = bundle:getInt(LOCKED_DOOR_X)
	self.lockedDoor.y = bundle:getInt(LOCKED_DOOR_Y)

	self.warnState = bundle:getInt(WARN_STATE)
	self.lockTriggered = bundle:getBoolean(LOCK_TRIGGERED)
end

-- ---------- VaultFinalRoom.MarkerTiles (public static, a CustomTilemap) ----------

local MarkerTiles = Class.new(PREFIX .. "MarkerTiles", CustomTilemap)
VaultFinalRoom.MarkerTiles = MarkerTiles

function MarkerTiles:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST
	self.tileW = 9
	self.tileH = 9

	self.TEX_WIDTH = 256
end

function MarkerTiles:create(): any
	local v = CustomTilemap.create(self)
	v:map(self:mapSimpleImage(5, 4, self.TEX_WIDTH), 9)
	return v
end

function MarkerTiles:image(tileX: number, tileY: number): any
	--no examine image on sides
	if tileX == 0 or tileY == 0 or tileX == self.tileW - 1 or tileY == self.tileH - 1 then
		return nil
	end
	--...or corners 1 in from the sides
	if (tileX == 1 or tileX == self.tileW - 2) and (tileY == 1 or tileY == self.tileH - 2) then
		return nil
	end
	return CustomTilemap.image(self, tileX, tileY)
end

function MarkerTiles:name(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "name")
end

function MarkerTiles:desc(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "desc")
end

function MarkerTiles:restoreFromBundle(bundle: any)
	CustomTilemap.restoreFromBundle(self, bundle)

	--prior to BETA-4
	if self.tileW == 7 then
		self.tileW = 9
		self.tileH = 9
		self.tileX -= 1
		self.tileY -= 1
	end
end

-- ---------- VaultFinalRoom.FinalRoomDoor (public static, a CustomTilemap) ----------

local FinalRoomDoor = Class.new(PREFIX .. "FinalRoomDoor", CustomTilemap)
VaultFinalRoom.FinalRoomDoor = FinalRoomDoor

function FinalRoomDoor:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST
	self.tileW = 1
	self.tileH = 1
end

function FinalRoomDoor:create(): any
	local v = CustomTilemap.create(self)
	local data = JArray.new(1, 0)
	self:updateCell(0, data)
	v:map(data, self.tileW)
	return v
end

function FinalRoomDoor:updateCell(_cell: number, data: any): boolean
	self:updateAll(data)
	return true
end

function FinalRoomDoor:updateAll(data: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local map = Dungeon.level.map
	local w = Dungeon.level:width()
	local cell = self.tileX + self.tileY * w

	--Horizontal
	if map[cell + w] ~= Terrain.WALL then
		if map[cell] == Terrain.OPEN_DOOR or map[cell] == Terrain.EMBERS then
			data[0] = 16 * 9 + 1
		elseif map[cell] == Terrain.DOOR then
			data[0] = 16 * 9 + 2
		elseif map[cell] == Terrain.LOCKED_DOOR then
			data[0] = 16 * 9 + (if Dungeon.level.locked then 3 else 2)
		end
		if map[cell + w] ~= Terrain.EMPTY_SP then
			data[0] += 16
		elseif map[cell - w] ~= Terrain.EMPTY_SP then
			data[0] += 32
		end

	--Vertical
	else
		data[0] = 16 * 12

		if map[cell - 1] ~= Terrain.EMPTY_SP then
			data[0] += 1
		elseif map[cell + 1] ~= Terrain.EMPTY_SP then
			data[0] += 2
		end
	end
end

function FinalRoomDoor:image(_tileX: number, _tileY: number): any
	local Dungeon = J.Dungeon
	if Dungeon.level.map[self.tileX + self.tileY * Dungeon.level:width()] == J.Terrain.EMBERS then
		return nil
	end
	--always shows the door as facing the hero
	local img = Class.make(J.Image, self.texture)
	if not Dungeon.level.locked then
		img:frame(32, 140, 16, 16)
	else
		img:frame(48, 140, 16, 16)
	end
	return img
end

function FinalRoomDoor:desc(tileX: number, tileY: number): string?
	local Messages = J.Messages
	if Messages.lang() == J.Languages.ENGLISH then
		if not J.Dungeon.level.locked then
			return Messages.get(self, "desc")
		else
			return Messages.get(self, "desc_locked")
		end
	else
		return CustomTilemap.desc(self, tileX, tileY)
	end
end

-- ---------- VaultFinalRoom.FinalRoomDoorOverhang (public static, a CustomTilemap) ----------

local FinalRoomDoorOverhang = Class.new(PREFIX .. "FinalRoomDoorOverhang", CustomTilemap)
VaultFinalRoom.FinalRoomDoorOverhang = FinalRoomDoorOverhang

function FinalRoomDoorOverhang:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST
	self.tileW = 1
	self.tileH = 2 --always placed 1 tile above door, for vertical overlap
end

function FinalRoomDoorOverhang:create(): any
	local v = CustomTilemap.create(self)
	local data = JArray.new(2, 0)
	self:updateCell(0, data)
	v:map(data, self.tileW)
	return v
end

function FinalRoomDoorOverhang:updateCell(_cell: number, data: any): boolean
	self:updateAll(data)
	return true
end

function FinalRoomDoorOverhang:updateAll(data: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local map = Dungeon.level.map
	local w = Dungeon.level:width()
	local cell = self.tileX + self.tileY * w + w --cell of the door

	--Horizontal
	if map[cell + w] ~= Terrain.WALL then
		data[1] = -1 --no second row for horizontal
		if map[cell] == Terrain.OPEN_DOOR or map[cell] == Terrain.EMBERS then
			data[0] = -1
		elseif map[cell] == Terrain.DOOR then
			data[0] = 16 * 8 + 2
		elseif map[cell] == Terrain.LOCKED_DOOR then
			data[0] = 16 * 8 + (if Dungeon.level.locked then 3 else 2)
		end

	--vertical
	else
		if map[cell] == Terrain.OPEN_DOOR or map[cell] == Terrain.EMBERS then
			data[0] = -1
			data[1] = -1
		elseif map[cell] == Terrain.DOOR then
			data[0] = 16 * 13
			data[1] = 16 * 13 + 3
		elseif map[cell] == Terrain.LOCKED_DOOR then
			data[0] = 16 * 13 + (if Dungeon.level.locked then 2 else 1)
			data[1] = 16 * 13 + (if Dungeon.level.locked then 7 else 4)
			if map[cell - 1] ~= Terrain.EMPTY_SP then
				data[1] += 1
			elseif map[cell + 1] ~= Terrain.EMPTY_SP then
				data[1] += 2
			end
		end
	end
end

-- ---------- VaultFinalRoom.VaultTreasure (public static, a CustomTilemap) ----------

local VaultTreasure = Class.new(PREFIX .. "VaultTreasure", CustomTilemap)
VaultFinalRoom.VaultTreasure = VaultTreasure

function VaultTreasure:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST
end

function VaultTreasure:create(): any
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local map = Dungeon.level.map
	local width = Dungeon.level:width()
	local v = CustomTilemap.create(self)
	local tileW = self.tileW
	local data = JArray.new(tileW * self.tileH, 0)
	--up to five banners, which we place unless there's a door

	for i = 0, data.length - 1 do
		data[i] = -1
		if i < tileW then
			if i == 0 then
				data[i] = 5 * 16 + 4
			end
			if i == tileW - 1 then
				data[i] = 5 * 16 + 3
			end
		else
			local cell = self.tileX + width * self.tileY
			cell += i % tileW + (i // tileW) * width
			if map[cell] == Terrain.PEDESTAL then
				data[i] = 7 * 16 + 3
			elseif map[cell - width] == Terrain.WALL or map[cell - width] == Terrain.WALL_DECO then
				data[i] = 6 * 16 + 2
				if map[cell + 1] == Terrain.WALL then
					data[i] += 1
				elseif map[cell - 1] == Terrain.WALL then
					data[i] += 2
				end
			else
				if map[cell + 1] == Terrain.WALL then
					data[i] = 6 * 16 + 0
				elseif map[cell - 1] == Terrain.WALL then
					data[i] = 6 * 16 + 1
				else
					--plus 0 1 or 2
					data[i] = 7 * 16 + J.DungeonTileSheet.tileVariance[cell] // 34
				end
			end
		end
	end
	v:map(data, tileW)
	return v
end

function VaultTreasure:image(tileX: number, tileY: number): any
	if tileY < 1 then
		return nil
	end
	return CustomTilemap.image(self, tileX, tileY)
end

function VaultTreasure:desc(tileX: number, tileY: number): string?
	local Dungeon = J.Dungeon
	local cell = tileX + self.tileX + (tileY + self.tileY) * Dungeon.level:width()
	if Dungeon.level.map[cell] ~= J.Terrain.PEDESTAL then
		return J.Messages.get(self, "desc")
	else
		return CustomTilemap.desc(self, tileX, tileY)
	end
end

return VaultFinalRoom
