-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultTokensRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested TokenDoorFloor (a CustomTilemap). canConnect(Room) is
-- canConnectRoom (Room's naming, docs/PORTING.md section 9). Checked against the original's vault by
-- tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local VaultLongRoom = J.VaultLongRoom
local CustomTilemap = J.CustomTilemap
local VaultTokensRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultTokensRoom", VaultLongRoom)

function VaultTokensRoom:paint(level: any)
	local Painter, Terrain, Point, Random, Char = J.Painter, J.Terrain, J.Point, J.Random, J.Char
	local left, top = self.left, self.top
	local w = level:width()

	Painter.fill(level, self, Terrain.WALL)

	local c = self:center()

	if self:wide() then
		local leftDoor, rightDoor = 0, 0
		for _, d in self.connected:values() do
			if d.x < c.x then
				leftDoor = 1
				Painter.fill(level, left + 1, top + 1, (self:width() - 2) // 2, self:height() - 2, Terrain.EMPTY)
			else
				rightDoor = 1
				Painter.fill(level, c.x + 1, top + 1, (self:width() - 2) // 2, self:height() - 2, Terrain.EMPTY)
			end
		end

		Painter.fillDiamond(level, left + 3, top + 1, 9, 9, Terrain.WALL)
		Painter.fillDiamond(level, left + 9, top + 1, 9, 9, Terrain.WALL)
		Painter.fillDiamond(level, left + 5, top + 1, 9, 9, Terrain.EMPTY_SP)
		Painter.fillDiamond(level, left + 7, top + 1, 9, 9, Terrain.EMPTY_SP)
		Painter.fill(level, left + 4 - leftDoor, c.y, 13 + leftDoor + rightDoor, 1, Terrain.EMPTY)
		Painter.fill(level, left + 4, c.y, 13, 1, Terrain.EMPTY_SP)
	else
		local topdoor, bottomDoor = 0, 0
		for _, d in self.connected:values() do
			if d.y < c.y then
				topdoor = 1
				Painter.fill(level, left + 1, top + 1, self:width() - 2, (self:height() - 2) // 2, Terrain.EMPTY)
			else
				bottomDoor = 1
				Painter.fill(level, left + 1, c.y + 1, self:width() - 2, (self:height() - 2) // 2, Terrain.EMPTY)
			end
		end

		Painter.fillDiamond(level, left + 1, top + 3, 9, 9, Terrain.WALL)
		Painter.fillDiamond(level, left + 1, top + 9, 9, 9, Terrain.WALL)
		Painter.fillDiamond(level, left + 1, top + 5, 9, 9, Terrain.EMPTY_SP)
		Painter.fillDiamond(level, left + 1, top + 7, 9, 9, Terrain.EMPTY_SP)
		Painter.fill(level, c.x, top + 4 - topdoor, 1, 13 + topdoor + bottomDoor, Terrain.EMPTY)
		Painter.fill(level, c.x, top + 4, 1, 13, Terrain.EMPTY_SP)
	end

	Painter.fillDiamond(level, c.x - 3, c.y - 3, 7, 7, Terrain.WALL)
	Painter.fill(level, c.x - 1, c.y - 1, 3, 3, Terrain.EMPTY_SP)

	Painter.fill(level, c.x - 2, c.y, 5, 1, Terrain.EMPTY_SP)
	Painter.fill(level, c.x, c.y - 1, 1, 5, Terrain.EMPTY_SP)

	Painter.set(level, c.x - 1, c.y - 1, Terrain.REGION_DECO_ALT)
	Painter.set(level, c.x + 1, c.y - 1, Terrain.REGION_DECO_ALT)

	local Carpet = J.Carpet
	local carpet = Class.make(Carpet)
	carpet:setRect(c.x - 1, c.y - 1, 3, 3)
	carpet:overrideTile(0, 0, Carpet.CITY_PEDESTAL_TL)
	carpet:overrideTile(2, 0, Carpet.CITY_PEDESTAL_TR)
	level.customTiles:add(carpet)

	Painter.set(level, c.x, c.y + 3, Terrain.LOCKED_DOOR)
	local door = Class.make(J.VaultTokenDoor)
	door.pos = c.x + (c.y + 3) * w
	level.mobs:add(door)

	local doorFloor = Class.make(VaultTokensRoom.TokenDoorFloor)
	doorFloor:pos(door.pos, level)
	level.customTiles:add(doorFloor)

	local mirror = Class.make(J.VaultMirror)
	mirror:createReward(J.Dungeon.hero.heroClass)
	mirror.pos = c.x + (c.y - 1) * w
	level.mobs:add(mirror)

	if Random.Int(2) == 0 then
		level:drop(level:createEquipment(3), c.x - 2 + c.y * w)
		level:drop(level:createConsumabe(3), c.x + 2 + c.y * w)
	else
		level:drop(level:createEquipment(3), c.x + 2 + c.y * w)
		level:drop(level:createConsumabe(3), c.x - 2 + c.y * w)
	end

	local enemy
	local toReturn = Class.make(J.ArrayList)
	repeat
		enemy = level:createMob()
		if Char.hasProp(enemy, Char.Property.LARGE) then
			toReturn:add(Class.of(enemy))
		end
	until not Char.hasProp(enemy, Char.Property.LARGE)
	-- `if (Random.Int(2) == 0) {...} else {...}`: both of the original's branches give the same
	-- positions, so the draw is made and its result not needed (joined for selene)
	local _ = Random.Int(2)
	local wanderPositions = JArray.of(
		level:pointToCell(Class.make(Point, c.x - 4, c.y)),
		level:pointToCell(Class.make(Point, c.x, c.y - 4)),
		level:pointToCell(Class.make(Point, c.x + 4, c.y)),
		level:pointToCell(Class.make(Point, c.x, c.y + 4))
	)
	local idx = Random.Int(4)
	enemy.pos = wanderPositions[idx]
	enemy:setupStealthGameplayWanderPositions(wanderPositions, idx)
	enemy.state = enemy.WANDERING
	level.mobs:add(enemy)

	for _, cls in toReturn do
		level:returnMob(cls)
	end
end

function VaultTokensRoom:canConnect(p: any): boolean
	if not VaultLongRoom.canConnect(self, p) then
		return false
	end
	if self:wide() then
		return p.x < self.left + 5 or p.x > self.right - 5
	else
		return p.y < self.top + 5 or p.y > self.bottom - 5
	end
end

function VaultTokensRoom:canConnectRoom(r: any): boolean
	if r:isEntrance() then
		return false
	end

	--must have at least 2 rooms between it and the entrance room
	for r1 in r.connected do
		if r1:isEntrance() then
			return false
		end
		for r2 in r1.connected do
			if r2:isEntrance() then
				return false
			end
		end
	end

	return VaultLongRoom.canConnectRoom(self, r)
end

function VaultTokensRoom:canPlaceItem(p: any, l: any): boolean
	return VaultLongRoom.canPlaceItem(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.EMPTY_SP
end

function VaultTokensRoom:canPlaceCharacter(p: any, l: any): boolean
	--no random placement in inner area
	return VaultLongRoom.canPlaceCharacter(self, p, l) and l.map[l:pointToCell(p)] ~= J.Terrain.EMPTY_SP
end

-- ---------- VaultTokensRoom.TokenDoorFloor (public static, a CustomTilemap) ----------

--basically just here so the floor looks like sp tiles
local TokenDoorFloor = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultTokensRoom$TokenDoorFloor",
	CustomTilemap
)
VaultTokensRoom.TokenDoorFloor = TokenDoorFloor

function TokenDoorFloor:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_QUEST
	self.tileW = 1
	self.tileH = 1
end

function TokenDoorFloor:create(): any
	local v = CustomTilemap.create(self)
	local data = JArray.new(1, 0)
	self:updateCell(0, data)
	v:map(data, self.tileW)
	return v
end

function TokenDoorFloor:updateCell(_cell: number, data: any): boolean
	local Dungeon = J.Dungeon
	local cell = self.tileX + self.tileY * Dungeon.level:width()
	if Dungeon.level.map[cell] ~= J.Terrain.DOOR then
		data[0] = 16 * 9 + 1
	else
		data[0] = 16 * 9
	end
	return true
end

function TokenDoorFloor:updateAll(data: any)
	self:updateCell(0, data)
end

return VaultTokensRoom
