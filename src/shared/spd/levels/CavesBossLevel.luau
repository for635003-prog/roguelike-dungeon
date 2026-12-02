-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/CavesBossLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested CityEntrance, EntranceTerrain, EntranceOverhang, ArenaVisuals
-- (CustomTilemaps) and PylonEnergy (a Blob). The private static layouts are module locals; the
-- static Rects are made in __clinit. PylonEnergy's private static energySourceSprite is a field of
-- PylonEnergy, which the outer class sets as Java's does; its anonymous DIRECTED_SPARKS factory is
-- made on first use.
--
-- Checked against the full dumps of tools/oracle/levelgen (floor 15) by
-- tests/spec/levelgen.spec.luau and by tests/spec/caves_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

local Level = J.Level
local CustomTilemap = J.CustomTilemap
local Blob = J.Blob
local CavesBossLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.CavesBossLevel", Level)

function CavesBossLevel:init()
	Level.init(self)
	self.color1 = 0x534f3e
	self.color2 = 0xb9d661

	self.customArenaVisuals = nil
end

function CavesBossLevel:playLevelMusic()
	local Music = J.Music
	local Assets = J.Assets
	if self.locked then
		if J.BossHealthBar.isBleeding() then
			Music.INSTANCE:play(Assets.Music.CAVES_BOSS_FINALE, true)
		else
			Music.INSTANCE:play(Assets.Music.CAVES_BOSS, true)
		end
	--if wall isn't broken
	elseif self.map[14 + 13 * self:width()] == J.Terrain.CUSTOM_DECO then
		Music.INSTANCE:end_()
	else
		local CavesLevel = J.CavesLevel
		Music.INSTANCE:playTracks(CavesLevel.CAVES_TRACK_LIST, CavesLevel.CAVES_TRACK_CHANCES, false)
	end
end

function CavesBossLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_CAVES
end

function CavesBossLevel:waterTex(): string?
	return J.Assets.Environment.WATER_CAVES
end

local WIDTH = 33
local HEIGHT = 42

function CavesBossLevel.__clinit()
	local Rect = J.Rect
	CavesBossLevel.diggableArea = Class.make(Rect, 2, 11, 31, 40)
	CavesBossLevel.mainArena = Class.make(Rect, 5, 14, 28, 37)
	CavesBossLevel.gate = Class.make(Rect, 14, 13, 19, 14)
end
CavesBossLevel.pylonPositions = JArray.of(4 + 13 * WIDTH, 28 + 13 * WIDTH, 4 + 37 * WIDTH, 28 + 37 * WIDTH)

-- forward declarations of the private builders below
local buildEntrance: (any) -> ()
local buildCorners: (any) -> ()

function CavesBossLevel:build(): boolean
	local Painter, Terrain, Random, Dungeon = J.Painter, J.Terrain, J.Random, J.Dungeon
	local PathFinder = J.PathFinder

	self:setSize(WIDTH, HEIGHT)

	Painter.fill(self, CavesBossLevel.gate, Terrain.CUSTOM_DECO)

	--set up main boss arena
	Painter.fillEllipse(self, CavesBossLevel.mainArena, Terrain.EMPTY)

	local w = self:width()
	local patch = J.Patch.generate(w, self:height() - 14, f32(0.15), 2, true)
	for i = 14 * w, self:length() - 1 do
		if self.map[i] == Terrain.EMPTY then
			if patch[i - 14 * w] then
				self.map[i] = Terrain.WATER
			elseif Random.Int(if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 4 else 8) == 0 then
				self.map[i] = Terrain.INACTIVE_TRAP
			end
		end
	end

	buildEntrance(self)
	buildCorners(self)

	Class.make(J.CavesPainter):paint(self, nil)

	--setup exit area above main boss arena
	Painter.fill(self, 0, 3, w, 4, Terrain.CHASM)
	Painter.fill(self, 6, 7, 21, 1, Terrain.CHASM)
	Painter.fill(self, 9, 3, 1, 6, Terrain.REGION_DECO_ALT)
	Painter.fill(self, 23, 3, 1, 6, Terrain.REGION_DECO_ALT)
	Painter.fill(self, 10, 8, 13, 1, Terrain.CHASM)
	Painter.fill(self, 12, 9, 9, 1, Terrain.CHASM)
	Painter.fill(self, 13, 10, 7, 1, Terrain.CHASM)
	Painter.fill(self, 14, 3, 5, 10, Terrain.EMPTY)

	--fill in special floor, statues, and exits
	Painter.fill(self, 15, 2, 3, 3, Terrain.EMPTY_SP)
	Painter.fill(self, 15, 5, 3, 1, Terrain.STATUE)
	Painter.fill(self, 15, 7, 3, 1, Terrain.STATUE)
	Painter.fill(self, 15, 9, 3, 1, Terrain.STATUE)
	Painter.fill(self, 16, 5, 1, 6, Terrain.EMPTY_SP)
	Painter.fill(self, 15, 0, 3, 3, Terrain.EXIT)

	local LevelTransition = J.LevelTransition
	local exitCell = 16 + 2 * w
	local exit = Class.make(LevelTransition, self, exitCell, LevelTransition.Type.REGULAR_EXIT)
	exit:set(14, 0, 18, 2)
	self.transitions:add(exit)

	local customVisuals = Class.make(CavesBossLevel.CityEntrance)
	customVisuals:setRect(0, 0, w, 11)
	self.customTiles:add(customVisuals)

	customVisuals = Class.make(CavesBossLevel.EntranceTerrain)
	customVisuals:setRect(WIDTH // 2 - 2, 0, 5, 11)
	self.customTerrain:add(customVisuals)

	customVisuals = Class.make(CavesBossLevel.EntranceOverhang)
	customVisuals:setRect(0, 0, w, 11)
	self.customWalls:add(customVisuals)

	customVisuals = Class.make(CavesBossLevel.ArenaVisuals)
	self.customArenaVisuals = customVisuals
	customVisuals:setRect(0, 12, w, 27)
	self.customTiles:add(customVisuals)

	--ensures that all pylons can be reached without stepping over water or wires
	local length = self:length()
	local pass = JArray.new(length, false)
	for i = 0, length - 1 do
		local t = self.map[i]
		pass[i] = t == Terrain.EMPTY or t == Terrain.EMPTY_SP or t == Terrain.EMPTY_DECO
	end
	PathFinder.buildDistanceMap(16 + 25 * w, pass)
	for _, i in CavesBossLevel.pylonPositions do
		if PathFinder.distance[i] == Jm.INT_MAX then
			return false
		end
	end
	return true
end

function CavesBossLevel:restoreFromBundle(bundle: any)
	Level.restoreFromBundle(self, bundle)

	for _, c in self.customTiles do
		if Class.isA(c, CavesBossLevel.ArenaVisuals) then
			self.customArenaVisuals = c
		end
	end
end

function CavesBossLevel:createMobs()
	for _, i in CavesBossLevel.pylonPositions do
		local pylon = Class.make(J.Pylon)
		pylon.pos = i
		self.mobs:add(pylon)
	end
end

function CavesBossLevel:addRespawner(): any
	return nil
end

function CavesBossLevel:createItems()
	local Random = J.Random
	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		local pos
		repeat
			pos = self:randomRespawnCell(nil)
		until pos ~= self:entrance()
		for _, i in bonesItems do
			self:drop(i, pos):setHauntedIfCursed().type = J.Heap.Type.REMAINS
		end
	end
	Random.popGenerator()
end

function CavesBossLevel:randomRespawnCell(ch: any): number
	local Actor, Char = J.Actor, J.Char
	local candidates = Class.make(J.ArrayList)
	for _, i in J.PathFinder.NEIGHBOURS8 do
		local cell = self:entrance() + i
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

function CavesBossLevel:setCellToWater(includeTraps: boolean, cell: number): boolean
	for _, i in CavesBossLevel.pylonPositions do
		if J.Dungeon.level:distance(cell, i) <= 1 then
			return false
		end
	end

	return Level.setCellToWater(self, includeTraps, cell)
end

function CavesBossLevel:invalidHeroPos(tile: number): boolean
	local gate, diggableArea = CavesBossLevel.gate, CavesBossLevel.diggableArea
	--hero cannot be above gate, or above arena, when gate is closed
	if self.map[gate.left + gate.top * self:width()] == J.Terrain.CUSTOM_DECO then
		local p = self:cellToPoint(tile)
		if p.y < diggableArea.top then
			return true
		elseif p.y < gate.bottom and p.x >= gate.left and p.x < gate.right then
			return true
		end
	end
	return Level.invalidHeroPos(self, tile)
end

function CavesBossLevel:occupyCell(ch: any)
	local Dungeon = J.Dungeon
	local gate = CavesBossLevel.gate
	--seal the level when the hero moves near to a pylon, the level isn't already sealed, and the gate hasn't been destroyed
	local gatePos = self:pointToCell(Class.make(J.Point, gate.left, gate.top))
	if ch == Dungeon.hero and not self.locked and self.solid[gatePos] then
		for _, pos in CavesBossLevel.pylonPositions do
			if Dungeon.level:distance(ch.pos, pos) <= 3 then
				self:seal()
				break
			end
		end
	end

	Level.occupyCell(self, ch)
end

function CavesBossLevel:seal()
	local Dungeon, Terrain, Random, PathFinder, Actor = J.Dungeon, J.Terrain, J.Random, J.PathFinder, J.Actor
	Level.seal(self)
	J.Statistics.qualifiedForBossChallengeBadge = true

	local entrance = self:entrance()
	Level.set(entrance, Terrain.WALL)

	local heap = Dungeon.level.heaps:get(entrance)
	while heap ~= nil and not heap:isEmpty() do
		local n
		repeat
			n = entrance + PathFinder.NEIGHBOURS8[Random.Int(8)]
		until Dungeon.level.passable[n]
		local dropped = Dungeon.level:drop(heap:pickUp(), n)
		dropped.seen = heap.seen
	end

	local ch = Actor.findChar(entrance)
	if ch ~= nil then
		local n
		repeat
			n = entrance + PathFinder.NEIGHBOURS8[Random.Int(8)]
		until Dungeon.level.passable[n]
		ch.pos = n
		ch.sprite:place(n)
	end

	J.GameScene.updateMap(entrance)
	Dungeon.observe()

	local Speck = J.Speck
	J.CellEmitter.get(entrance):start(Speck.factory(Speck.ROCK), f32(0.07), 10)
	J.PixelScene.shake(3, f32(0.7))
	J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)

	local mainArena = CavesBossLevel.mainArena
	local boss = Class.make(J.DM300)
	boss.state = boss.WANDERING
	repeat
		boss.pos = self:pointToCell(Random.element(mainArena:getPoints()))
	until not (
			not self.openSpace[boss.pos]
			or self.map[boss.pos] == Terrain.EMPTY_SP
			or Actor.findChar(boss.pos) ~= nil
		)
	J.GameScene.add(boss)

	J.Game.runOnRenderThread(function()
		J.Music.INSTANCE:play(J.Assets.Music.CAVES_BOSS, true)
	end)
end

function CavesBossLevel:unseal()
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	Level.unseal(self)

	self.blobs:get(CavesBossLevel.PylonEnergy):fullyClear()

	Level.set(self:entrance(), Terrain.ENTRANCE)
	local gate = CavesBossLevel.gate
	local i = gate.top * self:width()
	for j = gate.left, gate.right - 1 do
		Level.set(i + j, Terrain.EMPTY)
		if Dungeon.level.heroFOV[i + j] then
			J.CellEmitter.get(i + j):burst(J.BlastParticle.FACTORY, 10)
		end
	end
	J.GameScene.updateMap()

	if self.customArenaVisuals ~= nil then
		self.customArenaVisuals:updateState()
	end

	Dungeon.observe()

	J.Game.runOnRenderThread(function()
		local Music = J.Music
		Music.INSTANCE:fadeOut(5, function()
			Music.INSTANCE:end_()
		end)
	end)
end

function CavesBossLevel:activatePylon()
	local Dungeon, Random, Terrain = J.Dungeon, J.Random, J.Terrain
	local Pylon = J.Pylon
	local pylons = Class.make(J.ArrayList)
	for _, m in self.mobs do
		if Class.isA(m, Pylon) and m.alignment == J.Char.Alignment.NEUTRAL then
			pylons:add(m)
		end
	end

	if pylons:size() == 1 then
		pylons:get(0):activate()
	elseif not pylons:isEmpty() then
		local closest = nil
		for _, p in pylons do
			if
				closest == nil
				or self:trueDistance(p.pos, Dungeon.hero.pos) < self:trueDistance(closest.pos, Dungeon.hero.pos)
			then
				closest = p
			end
		end
		pylons:remove(closest)
		Random.element(pylons):activate()
	end

	for i = (CavesBossLevel.mainArena.top - 1) * self:width(), self:length() - 1 do
		local t = self.map[i]
		if t == Terrain.INACTIVE_TRAP or t == Terrain.WATER or t == Terrain.CUSTOM_DECO then
			J.GameScene.add(Blob.seed(i, 1, CavesBossLevel.PylonEnergy))
		end
	end
end

function CavesBossLevel:eliminatePylon()
	if self.customArenaVisuals ~= nil then
		self.customArenaVisuals:updateState()
	end
	local pylonsRemaining = 0
	for _, m in self.mobs do
		if Class.isA(m, J.DM300) then
			m:loseSupercharge()
			CavesBossLevel.PylonEnergy.energySourceSprite = m.sprite
		elseif Class.isA(m, J.Pylon) then
			pylonsRemaining += 1
		end
	end
	local finalPylonsRemaining = if J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 1 else 2
	if pylonsRemaining > finalPylonsRemaining then
		self.blobs:get(CavesBossLevel.PylonEnergy):fullyClear()
	end
end

function CavesBossLevel:tileName(tile: number): string
	local Terrain, Messages, CavesLevel = J.Terrain, J.Messages, J.CavesLevel
	if tile == Terrain.GRASS then
		return Messages.get(CavesLevel, "grass_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CavesLevel, "high_grass_name")
	elseif tile == Terrain.WATER then
		return Messages.get(CavesLevel, "water_name")
	elseif tile == Terrain.STATUE then
		--city statues are used
		return Messages.get(J.CityLevel, "statue_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CavesLevel, "region_deco_name")
	else
		return Level.tileName(self, tile)
	end
end

function CavesBossLevel:tileDesc(tile: number): string
	local Terrain, Messages, CavesLevel = J.Terrain, J.Messages, J.CavesLevel
	if tile == Terrain.WATER then
		return Level.tileDesc(self, tile) .. "\n\n" .. Messages.get(CavesBossLevel, "water_desc")
	elseif tile == Terrain.ENTRANCE or tile == Terrain.ENTRANCE_SP then
		return Messages.get(CavesLevel, "entrance_desc")
	elseif tile == Terrain.EXIT then
		--city exit is used
		return Messages.get(J.CityLevel, "exit_desc")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CavesLevel, "high_grass_desc")
	elseif tile == Terrain.WALL_DECO then
		return Messages.get(CavesLevel, "wall_deco_desc")
	elseif tile == Terrain.BOOKSHELF then
		return Messages.get(CavesLevel, "bookshelf_desc")
	--city statues are used
	elseif tile == Terrain.STATUE then
		return Messages.get(J.CityLevel, "statue_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CavesLevel, "region_deco_desc")
	else
		return Level.tileDesc(self, tile)
	end
end

function CavesBossLevel:addVisuals(): any
	Level.addVisuals(self)
	J.CavesLevel.addCavesVisuals(self, self.visuals)
	return self.visuals
end

--[[
	semi-randomized setup for entrance and corners
]]

local n = -1 --used when a tile shouldn't be changed
local W = 4 -- Terrain.WALL
local e = 1 -- Terrain.EMPTY
local s = 14 -- Terrain.EMPTY_SP

-- stylua: ignore
local entrance1 = JArray.of(
	n, n, n, n, n, n, n, n,
	n, n, n, n, n, n, n, n,
	n, n, n, n, W, e, W, W,
	n, n, n, W, W, e, W, W,
	n, n, W, W, e, e, e, e,
	n, n, e, e, e, W, W, e,
	n, n, W, W, e, W, e, e,
	n, n, W, W, e, e, e, e
)

-- stylua: ignore
local entrance2 = JArray.of(
	n, n, n, n, n, n, n, n,
	n, n, n, n, n, n, n, n,
	n, n, n, n, n, e, e, e,
	n, n, n, W, e, W, W, e,
	n, n, n, e, e, e, e, e,
	n, n, e, W, e, W, W, e,
	n, n, e, W, e, W, e, e,
	n, n, e, e, e, e, e, e
)

-- stylua: ignore
local entrance3 = JArray.of(
	n, n, n, n, n, n, n, n,
	n, n, n, n, n, n, n, n,
	n, n, n, n, n, n, n, n,
	n, n, n, W, W, e, W, W,
	n, n, n, W, W, e, W, W,
	n, n, n, e, e, e, e, e,
	n, n, n, W, W, e, W, e,
	n, n, n, W, W, e, e, e
)

-- stylua: ignore
local entrance4 = JArray.of(
	n, n, n, n, n, n, n, n,
	n, n, n, n, n, n, n, e,
	n, n, n, n, n, n, W, e,
	n, n, n, n, n, W, W, e,
	n, n, n, n, W, W, W, e,
	n, n, n, W, W, W, W, e,
	n, n, W, W, W, W, e, e,
	n, e, e, e, e, e, e, e
)

-- private void buildEntrance()
buildEntrance = function(self: any)
	local width = self:width()
	local map = self.map
	local entrance = 16 + 25 * width

	--entrance area
	local NW = entrance - 7 - 7 * width
	local NE = entrance + 7 - 7 * width
	local SE = entrance + 7 + 7 * width
	local SW = entrance - 7 + 7 * width

	local entranceTiles = J.Random.oneOf(entrance1, entrance2, entrance3, entrance4)
	for i = 0, entranceTiles.length - 1 do
		if i % 8 == 0 and i ~= 0 then
			NW += (width - 8)
			NE += (width + 8)
			SE -= (width - 8)
			SW -= (width + 8)
		end

		if entranceTiles[i] ~= n then
			local t = entranceTiles[i]
			map[SW] = t
			map[SE] = t
			map[NE] = t
			map[NW] = t
		end
		NW += 1
		NE -= 1
		SW += 1
		SE -= 1
	end

	J.Painter.set(self, entrance, J.Terrain.ENTRANCE)
	local LevelTransition = J.LevelTransition
	self.transitions:add(Class.make(LevelTransition, self, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
end

-- stylua: ignore
local corner1 = JArray.of(
	W, W, W, W, W, W, W, W, W, W,
	W, s, s, s, e, e, e, W, W, W,
	W, s, s, s, W, W, e, e, W, W,
	W, s, s, s, W, W, W, e, e, W,
	W, e, W, W, W, W, W, W, e, n,
	W, e, W, W, W, W, W, n, n, n,
	W, e, e, W, W, W, n, n, n, n,
	W, W, e, e, W, n, n, n, n, n,
	W, W, W, e, e, n, n, n, n, n,
	W, W, W, W, n, n, n, n, n, n
)

-- stylua: ignore
local corner2 = JArray.of(
	W, W, W, W, W, W, W, W, W, W,
	W, s, s, s, W, W, W, W, W, W,
	W, s, s, s, e, e, e, e, e, W,
	W, s, s, s, W, W, W, W, e, e,
	W, W, e, W, W, W, W, W, W, e,
	W, W, e, W, W, W, W, n, n, n,
	W, W, e, W, W, W, n, n, n, n,
	W, W, e, W, W, n, n, n, n, n,
	W, W, e, e, W, n, n, n, n, n,
	W, W, W, e, e, n, n, n, n, n
)

-- stylua: ignore
local corner3 = JArray.of(
	W, W, W, W, W, W, W, W, W, W,
	W, s, s, s, W, W, W, W, W, W,
	W, s, s, s, e, e, e, e, W, W,
	W, s, s, s, W, W, W, e, W, W,
	W, W, e, W, W, W, W, e, W, n,
	W, W, e, W, W, W, W, e, e, n,
	W, W, e, W, W, W, n, n, n, n,
	W, W, e, e, e, e, n, n, n, n,
	W, W, W, W, W, e, n, n, n, n,
	W, W, W, W, n, n, n, n, n, n
)

-- stylua: ignore
local corner4 = JArray.of(
	W, W, W, W, W, W, W, W, W, W,
	W, s, s, s, W, W, W, W, W, W,
	W, s, s, s, e, e, e, W, W, W,
	W, s, s, s, W, W, e, W, W, W,
	W, W, e, W, W, W, e, W, W, n,
	W, W, e, W, W, W, e, e, n, n,
	W, W, e, e, e, e, e, n, n, n,
	W, W, W, W, W, e, n, n, n, n,
	W, W, W, W, W, n, n, n, n, n,
	W, W, W, W, n, n, n, n, n, n
)

-- private void buildCorners()
buildCorners = function(self: any)
	local width = self:width()
	local map = self.map
	local NW = 2 + 11 * width
	local NE = 30 + 11 * width
	local SE = 30 + 39 * width
	local SW = 2 + 39 * width

	local cornerTiles = J.Random.oneOf(corner1, corner2, corner3, corner4)
	for i = 0, cornerTiles.length - 1 do
		if i % 10 == 0 and i ~= 0 then
			NW += (width - 10)
			NE += (width + 10)
			SE -= (width - 10)
			SW -= (width + 10)
		end

		if cornerTiles[i] ~= n then
			local t = cornerTiles[i]
			map[SW] = t
			map[SE] = t
			map[NE] = t
			map[NW] = t
		end
		NW += 1
		NE -= 1
		SW += 1
		SE -= 1
	end
end

--[[
	Visual Effects
]]

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.CavesBossLevel$"

-- ---------- CavesBossLevel.CityEntrance (public static, a CustomTilemap) ----------

local CityEntrance = Class.new(PREFIX .. "CityEntrance", CustomTilemap)
CavesBossLevel.CityEntrance = CityEntrance

function CityEntrance:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_BOSS
end

-- stylua: ignore
local cityEntryWay = JArray.of(
	-1,  7,  7,  7, -1,
	-1,  1,  2,  3, -1,
	 8,  1,  2,  3, 12,
	16,  9, 10, 11, 20,
	16, 16, 22, 20, 20,
	16, 17, 18, 19, 20,
	16, 16, 18, 20, 20,
	16, 17, 18, 19, 20,
	16, 16, 18, 20, 20,
	16, 17, 18, 19, 20,
	24, 25, 26, 27, 28
)

function CityEntrance:create(): any
	local v = CustomTilemap.create(self)
	local tileW = self.tileW
	local data = JArray.new(tileW * self.tileH, 0)
	local entryPos = 0
	local i = 0
	while i < data.length do
		--override the entryway
		if i % tileW == tileW // 2 - 2 then
			for _ = 1, 4 do
				data[i] = cityEntryWay[entryPos]
				i += 1
				entryPos += 1
			end
			data[i] = cityEntryWay[entryPos]
			entryPos += 1

		--otherwise check if we are on row 2 or 3, in which case we need to override walls
		else
			if i // tileW == 2 then
				data[i] = 13
			elseif i // tileW == 3 then
				--except on two columns specifically, where we have metal structures
				if i % tileW == 9 or i % tileW == 23 then
					data[i] = -1
				else
					data[i] = 21
				end
			else
				data[i] = -1
			end
		end
		i += 1
	end

	v:map(data, tileW)
	return v
end

-- ---------- CavesBossLevel.EntranceTerrain (public static, a CustomTilemap) ----------

local EntranceTerrain = Class.new(PREFIX .. "EntranceTerrain", CustomTilemap)
CavesBossLevel.EntranceTerrain = EntranceTerrain

function EntranceTerrain:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_BOSS
end

-- stylua: ignore
local terrainEntryWay = JArray.of(
	-1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1,
	 8, -1, -1, -1, 12,
	30, -1, -1, -1, 31,
	-1, -1, -1, -1, -1,
	-1, 17, -1, 19, -1,
	-1, -1, -1, -1, -1,
	-1, 17, -1, 19, -1,
	-1, -1, -1, -1, -1,
	-1, 17, -1, 19, -1,
	-1, -1, -1, -1, -1
)

function EntranceTerrain:create(): any
	local v = CustomTilemap.create(self)
	local data = JArray.new(self.tileW * self.tileH, 0)
	local entryPos = 0
	for i = 0, data.length - 1 do
		data[i] = terrainEntryWay[entryPos]
		entryPos += 1
	end

	v:map(data, self.tileW)
	return v
end

function EntranceTerrain:image(_tileX: number, _tileY: number): any
	return nil
end

-- ---------- CavesBossLevel.EntranceOverhang (public static, a CustomTilemap) ----------

local EntranceOverhang = Class.new(PREFIX .. "EntranceOverhang", CustomTilemap)
CavesBossLevel.EntranceOverhang = EntranceOverhang

function EntranceOverhang:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_BOSS
end

-- stylua: ignore
local overhangEntryWay = JArray.of(
	 0,  7,  7,  7,  4,
	 0, 15, 15, 15,  4,
	-1, 23, 23, 23, -1,
	-1, -1, -1, -1, -1,
	-1,  6, -1, 14, -1,
	-1, -1, -1, -1, -1,
	-1,  6, -1, 14, -1,
	-1, -1, -1, -1, -1,
	-1,  6, -1, 14, -1,
	-1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1
)

function EntranceOverhang:create(): any
	local v = CustomTilemap.create(self)
	local tileW = self.tileW
	local data = JArray.new(tileW * self.tileH, 0)
	local entryPos = 0
	local i = 0
	while i < data.length do
		--copy over this row of the entryway
		if i % tileW == tileW // 2 - 2 then
			for _ = 1, 4 do
				data[i] = overhangEntryWay[entryPos]
				i += 1
				entryPos += 1
			end
			data[i] = overhangEntryWay[entryPos]
			entryPos += 1
		else
			data[i] = -1
		end
		i += 1
	end
	v:map(data, tileW)
	return v
end

-- ---------- CavesBossLevel.ArenaVisuals (public static, a CustomTilemap) ----------

local ArenaVisuals = Class.new(PREFIX .. "ArenaVisuals", CustomTilemap)
CavesBossLevel.ArenaVisuals = ArenaVisuals

function ArenaVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_BOSS
end

function ArenaVisuals:create(): any
	local v = CustomTilemap.create(self)
	self:updateState()

	return v
end

function ArenaVisuals:updateState()
	if self.vis ~= nil then
		local Dungeon, Terrain, Actor = J.Dungeon, J.Terrain, J.Actor
		local level = Dungeon.level
		local tileW = self.tileW
		local data = JArray.new(tileW * self.tileH, 0)
		local j = level:width() * self.tileY
		local i = 0
		while i < data.length do
			if level.map[j] == Terrain.EMPTY_SP then
				for _, k in CavesBossLevel.pylonPositions do
					if k == j then
						if level.locked and not Class.isA(Actor.findChar(k), J.Pylon) then
							data[i] = 38
						else
							data[i] = -1
						end
					elseif level:adjacent(k, j) then
						local w = level:width()
						data[i] = 54 + (j % w + 8 * (j // w)) - (k % w + 8 * (k // w))
					end
				end
			elseif level.map[j] == Terrain.INACTIVE_TRAP then
				data[i] = 37
			elseif CavesBossLevel.gate:inside(level:cellToPoint(j)) then
				local idx = if level.solid[j] then 40 else 32
				for _ = 1, 4 do
					data[i] = idx
					i += 1
					idx += 1
				end
				data[i] = idx
				j += 4
			else
				data[i] = -1
			end

			j += 1
			i += 1
		end
		self.vis:map(data, tileW)
	end
end

function ArenaVisuals:name(tileX: number, tileY: number): string?
	local Dungeon, Terrain, Messages = J.Dungeon, J.Terrain, J.Messages
	local i = tileX + self.tileW * (tileY + self.tileY)
	if Dungeon.level.map[i] == Terrain.INACTIVE_TRAP then
		return Messages.get(CavesBossLevel, "wires_name")
	elseif CavesBossLevel.gate:inside(Dungeon.level:cellToPoint(i)) then
		return Messages.get(CavesBossLevel, "gate_name")
	end

	return CustomTilemap.name(self, tileX, tileY)
end

function ArenaVisuals:desc(tileX: number, tileY: number): string?
	local Dungeon, Terrain, Messages = J.Dungeon, J.Terrain, J.Messages
	local i = tileX + self.tileW * (tileY + self.tileY)
	if Dungeon.level.map[i] == Terrain.INACTIVE_TRAP then
		return Messages.get(CavesBossLevel, "wires_desc")
	elseif CavesBossLevel.gate:inside(Dungeon.level:cellToPoint(i)) then
		if Dungeon.level.solid[i] then
			return Messages.get(CavesBossLevel, "gate_desc")
		else
			return Messages.get(CavesBossLevel, "gate_desc_broken")
		end
	end
	return CustomTilemap.desc(self, tileX, tileY)
end

function ArenaVisuals:image(tileX: number, tileY: number): any
	local i = tileX + self.tileW * (tileY + self.tileY)
	for _, k in CavesBossLevel.pylonPositions do
		if J.Dungeon.level:distance(i, k) <= 1 then
			return nil
		end
	end

	return CustomTilemap.image(self, tileX, tileY)
end

-- ---------- CavesBossLevel.PylonEnergy (public static, a Blob) ----------

local PylonEnergy = Class.new(PREFIX .. "PylonEnergy", Blob)
CavesBossLevel.PylonEnergy = PylonEnergy

-- private static CharSprite energySourceSprite
PylonEnergy.energySourceSprite = nil :: any

function PylonEnergy:evolve()
	local Dungeon, Actor, Buff, Random = J.Dungeon, J.Actor, J.Buff, J.Random
	local level = Dungeon.level
	local off, cur = self.off, self.cur
	for cell = 0, level:length() - 1 do
		if level:insideMap(cell) then
			off[cell] = cur[cell]

			--instantly spreads to water cells
			if off[cell] == 0 and level.water[cell] then
				self.area:union(cell % level:width(), cell // level:width())
				off[cell] += 1
			end

			self.volume += off[cell]

			if off[cell] > 0 then
				local ch = Actor.findChar(cell)
				if ch ~= nil and not Class.isA(ch, J.DM300) and not ch.flying then
					if Class.isA(ch, J.Mob) then
						--incredibly specific but I'll 100% get a bug report in a year if I don't add this
						local Tracker = J.Trap.HazardAssistTracker
						Buff.prolong(ch, Tracker, Tracker.DURATION)
					end

					J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
					ch:damage(Random.NormalIntRange(6, 12), Class.make(J.Electricity))
					ch.sprite:flash()

					if ch == Dungeon.hero then
						local source = PylonEnergy.energySourceSprite
						if source ~= nil and Class.isA(source, J.PylonSprite) then
							--took damage while DM-300 was supercharged
							J.Statistics.qualifiedForBossChallengeBadge = false
						end
						J.Statistics.bossScores[2] -= 200
						if not ch:isAlive() then
							Dungeon.fail(J.DM300)
							J.GLog.n(J.Messages.get(J.Electricity, "ondeath"))
						end
					end
				end
			end
		end
	end
end

function PylonEnergy:fullyClear()
	Blob.fullyClear(self)
	PylonEnergy.energySourceSprite = nil
end

local directedSparks: any = nil
-- private static Emitter.Factory DIRECTED_SPARKS, the anonymous factory, made on first use
local function DIRECTED_SPARKS(): any
	if directedSparks == nil then
		directedSparks = Class.make(J.Emitter.Factory)
		directedSparks.emit = function(_self: any, emitter: any, _index: number, x: number, y: number)
			if PylonEnergy.energySourceSprite == nil then
				for _, c in J.Actor.chars() do
					if Class.isA(c, J.Pylon) and c.alignment ~= J.Char.Alignment.NEUTRAL then
						PylonEnergy.energySourceSprite = c.sprite
						break
					elseif Class.isA(c, J.DM300) then
						PylonEnergy.energySourceSprite = c.sprite
					end
				end
				if PylonEnergy.energySourceSprite == nil then
					return
				end
			end

			local source = PylonEnergy.energySourceSprite
			local dist = f32(math.max(math.abs(source.x - x), math.abs(source.y - y)))
			dist = J.GameMath.gate(0, f32(dist - 40), 320)
			--more sparks closer up
			if J.Random.Float(360) > dist then
				local sp = emitter:recycle(J.SparkParticle)
				sp:resetAttracting(x, y, source)
			end
		end
		directedSparks.lightMode = function(_self: any): boolean
			return true
		end
	end
	return directedSparks
end

function PylonEnergy:tileDesc(): string?
	return J.Messages.get(CavesBossLevel, "energy_desc")
end

function PylonEnergy:use(emitter: any)
	Blob.use(self, emitter)
	PylonEnergy.energySourceSprite = nil
	emitter:pour(DIRECTED_SPARKS(), f32(0.08))
end

return CavesBossLevel
