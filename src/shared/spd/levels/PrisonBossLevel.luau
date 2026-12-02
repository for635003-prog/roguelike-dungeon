-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/PrisonBossLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Tengu's floor, with its State enum and the nested FadingTraps, ExitVisual and ExitVisualWalls
-- (CustomTilemaps). The private methods are methods; the private static Rects and Points are made
-- by the static initializer, the terrain shorthands (W, D, e, E, C) and endMap are module locals.
-- FadingTraps' anonymous Actor and AlphaTweener are instances with their methods assigned.
-- The method state() keeps its name, so the field `state` is `_state` (docs/PORTING.md section 3).
-- Checked against the levelgen fixtures (floor 10) and, in its fight states as Tengu.damage reads
-- them, by tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

local Level = J.Level
local PrisonBossLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.PrisonBossLevel", Level)

local State = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.PrisonBossLevel$State",
	{ "START", "FIGHT_START", "FIGHT_PAUSE", "FIGHT_ARENA", "WON" }
)
PrisonBossLevel.State = State

local ENTRANCE_POS = 10 + 4 * 32

-- private statics, made by __clinit
local entranceRoom, startHallway, startCells, tenguCell, tenguCellCenter, tenguCellDoor, startTorches
local pauseSafeArea, arena, endStart, levelExit
local endMap: any

function PrisonBossLevel.__clinit()
	local Rect, Point, Terrain = J.Rect, J.Point, J.Terrain
	local function rect(l: number, t: number, r: number, b: number): any
		return Class.make(Rect, l, t, r, b)
	end
	local function point(x: number, y: number): any
		return Class.make(Point, x, y)
	end
	entranceRoom = rect(8, 2, 13, 8)
	startHallway = rect(9, 7, 12, 24)
	startCells = JArray.of(rect(5, 9, 10, 16), rect(11, 9, 16, 16), rect(5, 15, 10, 22), rect(11, 15, 16, 22))
	tenguCell = rect(6, 23, 15, 32)
	tenguCellCenter = point(10, 27)
	tenguCellDoor = point(10, 23)
	startTorches =
		JArray.of(point(10, 2), point(7, 9), point(13, 9), point(7, 15), point(13, 15), point(8, 23), point(12, 23))

	--area where items/chars are preserved when moving to the arena
	pauseSafeArea = rect(9, 2, 12, 12)

	arena = rect(3, 1, 18, 16)

	local W = Terrain.WALL
	local D = Terrain.WALL_DECO
	local e = Terrain.EMPTY
	local E = Terrain.EXIT
	local C = Terrain.CHASM

	endStart = point(startHallway.left + 2, startHallway.top + 2)
	levelExit = point(endStart.x + 11, endStart.y + 6)
	-- stylua: ignore
	endMap = JArray.from({
		W, W, D, W, W, W, W, W, W, W, W, W, W, W,
		W, e, e, e, W, W, W, W, W, W, W, W, W, W,
		W, e, e, e, e, e, e, e, e, W, W, W, W, W,
		e, e, e, e, e, e, e, e, e, e, e, e, W, W,
		e, e, e, e, e, e, e, e, e, e, e, e, e, W,
		e, e, e, C, C, C, C, C, C, C, C, e, e, W,
		e, W, C, C, C, C, C, C, C, C, C, E, E, W,
		e, e, e, C, C, C, C, C, C, C, C, E, E, W,
		e, e, e, e, e, C, C, C, C, C, C, E, E, W,
		e, e, e, e, e, e, e, W, W, W, C, C, C, W,
		W, e, e, e, e, e, W, W, W, W, C, C, C, W,
		W, e, e, e, e, W, W, W, W, W, W, C, C, W,
		W, W, W, W, W, W, W, W, W, W, W, C, C, W,
		W, W, W, W, W, W, W, W, W, W, W, C, C, W,
		W, D, W, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		e, e, e, W, W, W, W, W, W, W, W, C, C, W,
		W, W, W, W, W, W, W, W, W, W, W, C, C, W
	})
end

function PrisonBossLevel:init()
	Level.init(self)
	self.color1 = 0x6a723d
	self.color2 = 0x88924c

	--the player should be able to see all of Tengu's arena
	self.viewDistance = 12

	self._state = nil :: any
	self.tengu = nil :: any

	--keep track of removed items as the level is changed. Dump them back into the level at the end.
	self.storedItems = Class.make(J.ArrayList)

	self.triggered = JArray.of(false, false, false, false)
end

function PrisonBossLevel:playLevelMusic()
	local Music = J.Music
	if self._state == State.START then
		Music.INSTANCE:end_()
	elseif self._state == State.WON then
		local PrisonLevel = J.PrisonLevel
		Music.INSTANCE:playTracks(PrisonLevel.PRISON_TRACK_LIST, PrisonLevel.PRISON_TRACK_CHANCES, false)
	else
		Music.INSTANCE:play(J.Assets.Music.PRISON_BOSS, true)
	end
end

function PrisonBossLevel:state(): any
	return self._state
end

function PrisonBossLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_PRISON
end

function PrisonBossLevel:waterTex(): string?
	return J.Assets.Environment.WATER_PRISON
end

local STATE = "state"
local TENGU = "tengu"
local STORED_ITEMS = "storeditems"
local TRIGGERED = "triggered"

function PrisonBossLevel:storeInBundle(bundle: any)
	Level.storeInBundle(self, bundle)
	bundle:put(STATE, self._state)
	bundle:put(TENGU, self.tengu)
	bundle:put(STORED_ITEMS, self.storedItems)
	bundle:put(TRIGGERED, self.triggered)
end

function PrisonBossLevel:restoreFromBundle(bundle: any)
	Level.restoreFromBundle(self, bundle)
	self._state = bundle:getEnum(STATE, State)

	--in some states tengu won't be in the world, in others he will be.
	if self._state == State.START or self._state == State.FIGHT_PAUSE then
		self.tengu = bundle:get(TENGU)
	else
		for _, mob in self.mobs do
			if Class.isA(mob, J.Tengu) then
				self.tengu = mob
				break
			end
		end
	end

	for _, item in bundle:getCollection(STORED_ITEMS) do
		self.storedItems:add(item)
	end

	self.triggered = bundle:getBooleanArray(TRIGGERED)
end

function PrisonBossLevel:build(): boolean
	self:setSize(32, 32)

	self._state = State.START
	self:setMapStart()

	return true
end

function PrisonBossLevel:setMapStart()
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition
	self.transitions:add(Class.make(LevelTransition, self, ENTRANCE_POS, LevelTransition.Type.REGULAR_ENTRANCE))

	Painter.fill(self, 0, 0, 32, 32, Terrain.WALL)

	--Start
	Painter.fill(self, entranceRoom, Terrain.WALL)
	Painter.fill(self, entranceRoom, 1, Terrain.EMPTY)
	Painter.set(self, ENTRANCE_POS, Terrain.ENTRANCE)

	Painter.fill(self, startHallway, Terrain.WALL)
	Painter.fill(self, startHallway, 1, Terrain.EMPTY)

	Painter.set(self, startHallway.left + 1, startHallway.top, Terrain.DOOR)

	for _, r in startCells do
		Painter.fill(self, r, Terrain.WALL)
		Painter.fill(self, r, 1, Terrain.EMPTY)
	end

	Painter.set(self, startHallway.left, startHallway.top + 5, Terrain.DOOR)
	Painter.set(self, startHallway.right - 1, startHallway.top + 5, Terrain.DOOR)
	Painter.set(self, startHallway.left, startHallway.top + 11, Terrain.DOOR)
	Painter.set(self, startHallway.right - 1, startHallway.top + 11, Terrain.DOOR)

	Painter.fill(self, tenguCell, Terrain.WALL)
	Painter.fill(self, tenguCell, 1, Terrain.EMPTY)

	Painter.set(self, tenguCell.left + 4, tenguCell.top, Terrain.LOCKED_DOOR)

	for _, p in startTorches do
		Painter.set(self, p, Terrain.WALL_DECO)
	end

	self:addCagesToCells()

	--we set up the exit for consistently with other levels, even though it's in the walls
	local exit = Class.make(LevelTransition, self, self:pointToCell(levelExit), LevelTransition.Type.REGULAR_EXIT)
	exit.right += 2
	exit.bottom += 3
	self.transitions:add(exit)
end

function PrisonBossLevel:setMapPause()
	local Painter, Terrain = J.Painter, J.Terrain
	self:setMapStart()
	self.transitions:clear()

	Painter.set(self, tenguCell.left + 4, tenguCell.top, Terrain.DOOR)

	Painter.fill(self, startCells[1].left, startCells[1].top + 3, 1, 7, Terrain.EMPTY)
	Painter.fill(self, startCells[1].left + 2, startCells[1].top + 2, 3, 10, Terrain.EMPTY)

	Painter.fill(self, entranceRoom, Terrain.WALL)
	Painter.set(self, startHallway.left + 1, startHallway.top, Terrain.EMPTY)
	Painter.set(self, startHallway.left + 1, startHallway.top + 1, Terrain.DOOR)

	self:addCagesToCells()
end

function PrisonBossLevel:setMapArena()
	local Painter, Terrain = J.Painter, J.Terrain
	self.transitions:clear()

	Painter.fill(self, 0, 0, 32, 32, Terrain.WALL)

	Painter.fill(self, arena, Terrain.WALL)
	Painter.fillEllipse(self, arena, 1, Terrain.EMPTY)
end

function PrisonBossLevel:setMapEnd()
	local Painter, Terrain, GameScene = J.Painter, J.Terrain, J.GameScene
	Painter.fill(self, 0, 0, 32, 32, Terrain.WALL)

	self:setMapStart()

	for _, h in self.heaps:valueList() do
		if Class.isA(h:peek(), J.IronKey) then
			h:destroy()
		end
	end

	local vis = Class.make(PrisonBossLevel.ExitVisual)
	vis:pos(11, 10)
	self.customTiles:add(vis)
	GameScene.add(vis, false)

	vis = Class.make(PrisonBossLevel.ExitVisualWalls)
	vis:pos(11, 10)
	self.customWalls:add(vis)
	GameScene.add(vis, true)

	Painter.set(self, tenguCell.left + 4, tenguCell.top, Terrain.DOOR)

	local cell = self:pointToCell(endStart)
	local i = 0
	while cell < self:length() do
		JArray.copy(endMap, i, self.map, cell, 14)
		i += 14
		cell += self:width()
	end

	self:addCagesToCells()
end

function PrisonBossLevel:clearEntities(safeArea: any)
	local Dungeon = J.Dungeon
	for _, heap in self.heaps:valueList() do
		if safeArea == nil or not safeArea:inside(self:cellToPoint(heap.pos)) then
			for _, item in heap.items do
				if not Class.isA(item, J.Bomb) or item.fuse == nil then
					self.storedItems:add(item)
				end
			end
			heap:destroy()
		end
	end

	for _, b in Dungeon.hero:buffs(J.HeavyBoomerang.CircleBack) do
		if
			b:activeDepth() == Dungeon.depth
			and (safeArea == nil or not safeArea:inside(self:cellToPoint(b:returnPos())))
		then
			self.storedItems:add(b:cancel())
		end
	end

	for _, mob in Dungeon.level.mobs:toArray() do
		if mob ~= self.tengu and (safeArea == nil or not safeArea:inside(self:cellToPoint(mob.pos))) then
			mob:destroy()
			if mob.sprite ~= nil then
				mob.sprite:killAndErase()
			end
		end
	end
	for _, plant in self.plants:valueList() do
		if safeArea == nil or not safeArea:inside(self:cellToPoint(plant.pos)) then
			self.plants:remove(plant.pos)
		end
	end
end

function PrisonBossLevel:cleanMapState()
	self:buildFlagMaps()
	self:cleanWalls()

	local BArray = J.BArray
	BArray.setFalse(self.visited)
	BArray.setFalse(self.mapped)

	for _, blob in self.blobs:values() do
		blob:fullyClear()
	end
	self:addVisuals() --this also resets existing visuals
	self.traps:clear()

	for _, t in self.customTiles:toArray() do
		if Class.isA(t, PrisonBossLevel.FadingTraps) then
			t:remove()
		end
	end

	J.GameScene.resetMap()
	J.Dungeon.observe()
end

--randomly places up to 5 cages on tiles that are aside walls (but not torches or doors!)
function PrisonBossLevel:addCagesToCells()
	local Random, Terrain = J.Random, J.Terrain
	Random.pushGenerator(J.Dungeon.seedCurDepth())
	for _ = 0, 4 do
		local cell = self:randomPrisonCellPos()
		local valid = false
		for _, j in J.PathFinder.NEIGHBOURS4 do
			if self.map[cell + j] == Terrain.WALL then
				valid = true
			end
		end
		if valid then
			J.Painter.set(self, cell, Terrain.REGION_DECO)
		end
	end

	Random.popGenerator()
end

function PrisonBossLevel:addVisuals(): any
	Level.addVisuals(self)
	J.PrisonLevel.addPrisonVisuals(self, self.visuals)
	return self.visuals
end

-- Speck.WOOL burst at a cell, as progress() shows one
local function puff(cell: number)
	local Speck = J.Speck
	J.CellEmitter.get(cell):burst(Speck.factory(Speck.WOOL), 6)
end

function PrisonBossLevel:progress()
	local Dungeon, Actor, GameScene, Sample, Assets = J.Dungeon, J.Actor, J.GameScene, J.Sample, J.Assets
	local tengu = self.tengu
	local state = self._state
	if state == State.START then
		local tenguPos = self:pointToCell(tenguCellCenter)

		--if something is occupying Tengu's space, try to put him in an adjacent cell
		if Actor.findChar(tenguPos) ~= nil then
			local candidates = Class.make(J.ArrayList)
			for _, i in J.PathFinder.NEIGHBOURS8 do
				if Actor.findChar(tenguPos + i) == nil then
					candidates:add(tenguPos + i)
				end
			end

			if not candidates:isEmpty() then
				tenguPos = J.Random.element(candidates)
			--if there are no adjacent cells, wait and do nothing
			else
				return
			end
		end

		self:seal()
		J.Statistics.qualifiedForBossChallengeBadge = true
		Level.set(self:pointToCell(tenguCellDoor), J.Terrain.LOCKED_DOOR)
		GameScene.updateMap(self:pointToCell(tenguCellDoor))

		local tenguDoorPos = self:pointToCell(tenguCellDoor)
		local h = self.heaps:get(tenguDoorPos)
		if h ~= nil then
			for _, i in h.items do
				self:drop(i, tenguDoorPos + self:width()).sprite:drop(tenguDoorPos)
			end
			h:destroy()
		end

		--moves intelligent allies with the hero, preferring closer pos to cell door
		local doorPos = self:pointToCell(tenguCellDoor)
		local Mob = J.Mob
		Mob.holdAllies(self, doorPos)
		Mob.restoreAllies(self, Dungeon.hero.pos, doorPos)

		tengu.state = tengu.HUNTING
		tengu.pos = tenguPos
		GameScene.add(tengu, 1)
		tengu:notice()

		puff(tengu.pos)
		Sample.INSTANCE:play(Assets.Sounds.PUFF)

		self._state = State.FIGHT_START

		J.Game.runOnRenderThread(function()
			J.Music.INSTANCE:play(Assets.Music.PRISON_BOSS, true)
		end)
	elseif state == State.FIGHT_START then
		self:clearEntities(tenguCell) --clear anything not in tengu's cell

		self:setMapPause()
		self:cleanMapState()

		local d = tengu:buff(J.Doom)
		Actor.remove(tengu)
		self.mobs:remove(tengu)
		tengu:clearTime()
		J.TargetHealthIndicator.instance:target(nil)
		tengu.sprite:kill()
		if d ~= nil then
			tengu:add(d)
		end

		GameScene.flash(0x80FFFFFF)
		Sample.INSTANCE:play(Assets.Sounds.BLAST)

		self._state = State.FIGHT_PAUSE
	elseif state == State.FIGHT_PAUSE then
		Dungeon.hero:interrupt()

		self:clearEntities(pauseSafeArea)

		self:setMapArena()
		self:cleanMapState()

		tengu.state = tengu.HUNTING
		tengu.pos = (arena.left + arena:width() // 2) + self:width() * (arena.top + 2)
		GameScene.add(tengu, 1)
		tengu:notice()

		puff(tengu.pos)

		GameScene.flash(0x80FFFFFF)
		Sample.INSTANCE:play(Assets.Sounds.BLAST)

		self._state = State.FIGHT_ARENA
	elseif state == State.FIGHT_ARENA then
		self:unseal()

		local hero = Dungeon.hero
		hero:interrupt()
		hero.pos = tenguCell.left + 4 + (tenguCell.top + 2) * self:width()
		hero.sprite:interruptMotion()
		hero.sprite:place(hero.pos)
		J.Camera.main:snapTo(hero.sprite:center())

		tengu.pos = self:pointToCell(tenguCellCenter)
		tengu.sprite:place(tengu.pos)

		--remove all mobs, but preserve allies
		local Char = J.Char
		local allies = Class.make(J.ArrayList)
		for _, m in self.mobs:toArray() do
			if m.alignment == Char.Alignment.ALLY and not m:properties():contains(Char.Property.IMMOVABLE) then
				allies:add(m)
				self.mobs:remove(m)
			end
		end

		self:setMapEnd()

		for _, m in allies do
			repeat
				m.pos = self:randomTenguCellPos()
			until not (self:findMob(m.pos) ~= nil or m.pos == hero.pos)
			if m.sprite ~= nil then
				m.sprite:place(m.pos)
			end
			self.mobs:add(m)
		end

		tengu:die(hero)

		self:clearEntities(tenguCell)
		self:cleanMapState()

		local Tengu = J.Tengu
		for _, item in self.storedItems do
			if
				not Class.isA(item, Tengu.BombAbility.BombItem)
				and not Class.isA(item, Tengu.ShockerAbility.ShockerItem)
			then
				self:drop(item, self:randomTenguCellPos())
			end
		end

		GameScene.flash(0x80FFFFFF)
		Sample.INSTANCE:play(Assets.Sounds.BLAST)

		self._state = State.WON
		J.Game.runOnRenderThread(function()
			local Music = J.Music
			Music.INSTANCE:fadeOut(5, function()
				Music.INSTANCE:end_()
			end)
		end)
	end
end

function PrisonBossLevel:occupyCell(ch: any)
	if ch == J.Dungeon.hero then
		if self._state == State.START then
			if self:cellToPoint(ch.pos).y > tenguCell.top then
				self:progress()
			end
		elseif self._state == State.FIGHT_PAUSE then
			if self:cellToPoint(ch.pos).y <= startHallway.top + 1 then
				self:progress()
			end
		end
	end

	Level.occupyCell(self, ch)
end

function PrisonBossLevel:createMobs()
	--We want to keep track of tengu independently of other mobs, he's not always in the level.
	self.tengu = Class.make(J.Tengu)
end

function PrisonBossLevel:addRespawner(): any
	return nil
end

function PrisonBossLevel:createItems()
	local Random = J.Random
	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		local pos
		repeat
			pos = self:randomRespawnCell(nil)
		until not (pos == self:entrance())
		for _, i in bonesItems do
			self:drop(i, pos):setHauntedIfCursed().type = J.Heap.Type.REMAINS
		end
	end
	Random.popGenerator()

	local pos
	repeat
		pos = self:randomPrisonCellPos()
	until not self.solid[pos]
	self:drop(Class.make(J.IronKey, 10), pos)
end

function PrisonBossLevel:getItemsToPreserveFromSealedResurrect(): any
	local items = Level.getItemsToPreserveFromSealedResurrect(self)

	items:addAll(self.storedItems)

	local Tengu = J.Tengu
	for _, i in items:toArray() do
		if Class.isA(i, Tengu.BombAbility.BombItem) or Class.isA(i, Tengu.ShockerAbility.ShockerItem) then
			items:remove(i)
		end
	end

	return items
end

function PrisonBossLevel:randomPrisonCellPos(): number
	local Random = J.Random
	local room = startCells[Random.Int(startCells.length)]

	return Random.IntRange(room.left + 1, room.right - 2)
		+ self:width() * Random.IntRange(room.top + 1, room.bottom - 2)
end

function PrisonBossLevel:randomTenguCellPos(): number
	local Random = J.Random
	return Random.IntRange(tenguCell.left + 1, tenguCell.right - 2)
		+ self:width() * Random.IntRange(tenguCell.top + 1, tenguCell.bottom - 2)
end

function PrisonBossLevel:cleanTenguCell()
	self.traps:clear()
	J.Painter.fill(self, tenguCell, 1, J.Terrain.EMPTY)
	self:buildFlagMaps()

	for _, vis in self.customTiles:toArray() do
		if Class.isA(vis, PrisonBossLevel.FadingTraps) then
			vis:remove()
		end
	end
end

function PrisonBossLevel:placeTrapsInTenguCell(fill: number)
	local Dungeon, PathFinder, Actor, Blob = J.Dungeon, J.PathFinder, J.Actor, J.Blob
	local tenguPoint = self:cellToPoint(self.tengu.pos)
	local heroPoint = self:cellToPoint(Dungeon.hero.pos)

	PathFinder.setMapSize(7, 7)

	local tenguPos = tenguPoint.x - (tenguCell.left + 1) + (tenguPoint.y - (tenguCell.top + 1)) * 7
	local heroPos = heroPoint.x - (tenguCell.left + 1) + (heroPoint.y - (tenguCell.top + 1)) * 7

	local trapsPatch

	--fill ramps up much faster during challenge, effectively 78%-90%
	if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
		fill = f32(f32(0.675) + f32(fill / f32(4)))
	end

	local tries = 0
	repeat
		tries += 1

		if tries >= 100 then
			tries = 0
			fill = f32(fill - f32(0.01))
		end

		trapsPatch = J.Patch.generate(7, 7, fill, 0, false)

		PathFinder.buildDistanceMap(tenguPos, J.BArray.not_(trapsPatch, nil))
	--note that the effective range of fill is 40%-90%
	--so distance to tengu starts at 3-6 tiles and scales up to 7-8 as fill increases
	until not (
			(PathFinder.distance[heroPos] < math.ceil(f32(7 * fill)))
			or (PathFinder.distance[heroPos] > math.ceil(f32(4 + f32(4 * fill))))
		)
	-- the original prints `tries` to standard out here (System.out.println)

	PathFinder.setMapSize(self:width(), self:height())

	local Terrain, Speck = J.Terrain, J.Speck
	for i = 0, trapsPatch.length - 1 do
		if trapsPatch[i] then
			local x = i % 7
			local y = i // 7
			local cell = x + tenguCell.left + 1 + (y + tenguCell.top + 1) * self:width()
			if
				Blob.volumeAt(cell, J.StormCloud) == 0
				and Blob.volumeAt(cell, J.Regrowth) <= 9
				and Dungeon.level.plants:get(cell) == nil
				and Actor.findChar(cell) == nil
			then
				Level.set(cell, Terrain.SECRET_TRAP)
				self:setTrap(Class.make(J.TenguDartTrap):hide(), cell)
				J.CellEmitter.get(cell):burst(Speck.factory(Speck.LIGHT), 2)
			end
		end
	end

	local GameScene = J.GameScene
	GameScene.updateMap()

	local t = Class.make(PrisonBossLevel.FadingTraps)
	t.fadeDelay = 2
	t:setCoveringArea(tenguCell)
	GameScene.add(t, false)
	self.customTiles:add(t)
end

function PrisonBossLevel:randomRespawnCell(ch: any): number
	local Actor, Char = J.Actor, J.Char
	local candidates = Class.make(J.ArrayList)
	for _, i in J.PathFinder.NEIGHBOURS8 do
		local cell = ENTRANCE_POS + i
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

function PrisonBossLevel:tileName(tile: number): string
	local Terrain = J.Terrain
	if tile == Terrain.WATER then
		return J.Messages.get(J.PrisonLevel, "water_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return J.Messages.get(J.PrisonLevel, "region_deco_name")
	else
		return Level.tileName(self, tile)
	end
end

function PrisonBossLevel:tileDesc(tile: number): string
	local Terrain = J.Terrain
	if tile == Terrain.EMPTY_DECO then
		return J.Messages.get(J.PrisonLevel, "empty_deco_desc")
	elseif tile == Terrain.BOOKSHELF then
		return J.Messages.get(J.PrisonLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return J.Messages.get(J.PrisonLevel, "region_deco_desc")
	else
		return Level.tileDesc(self, tile)
	end
end

local CustomTilemap = J.CustomTilemap
local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.PrisonBossLevel$"
local TEX_WIDTH = 256

-- ---------- PrisonBossLevel.FadingTraps (public static) ----------
--TODO consider making this external to the prison boss level

local FadingTraps = Class.new(PREFIX .. "FadingTraps", CustomTilemap)
PrisonBossLevel.FadingTraps = FadingTraps

function FadingTraps:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.TERRAIN_FEATURES

	self.area = nil :: any

	self.fadeDuration = 1
	self.initialAlpha = f32(0.4)
	self.fadeDelay = 1
end

function FadingTraps:setCoveringArea(area: any)
	self.tileX = area.left
	self.tileY = area.top
	self.tileH = area.bottom - area.top
	self.tileW = area.right - area.left

	self.area = area
end

function FadingTraps:create(): any
	local Dungeon = J.Dungeon
	local v = CustomTilemap.create(self)
	local data = JArray.new(self.tileW * self.tileH, 0)
	local cell
	local t
	local i = 0
	for y = self.tileY, self.tileY + self.tileH - 1 do
		cell = self.tileX + y * Dungeon.level:width()
		for _ = self.tileX, self.tileX + self.tileW - 1 do
			t = Dungeon.level.traps:get(cell)
			if t ~= nil then
				data[i] = t.color + t.shape * 16
			else
				data[i] = -1
			end
			cell += 1
			i += 1
		end
	end

	v:map(data, self.tileW)
	self:setFade()
	return v
end

function FadingTraps:name(tileX: number, tileY: number): string?
	local Dungeon = J.Dungeon
	local cell = (self.tileX + tileX) + Dungeon.level:width() * (self.tileY + tileY)
	if Dungeon.level.traps:get(cell) ~= nil then
		return J.Messages.titleCase(Dungeon.level.traps:get(cell):name())
	end
	return CustomTilemap.name(self, tileX, tileY)
end

function FadingTraps:desc(tileX: number, tileY: number): string?
	local Dungeon = J.Dungeon
	local cell = (self.tileX + tileX) + Dungeon.level:width() * (self.tileY + tileY)
	if Dungeon.level.traps:get(cell) ~= nil then
		return Dungeon.level.traps:get(cell):desc()
	end
	return CustomTilemap.desc(self, tileX, tileY)
end

function FadingTraps:setFade()
	if self.vis == nil then
		return
	end

	local Actor = J.Actor
	self.vis:alpha(self.initialAlpha)
	local a = Class.make(Actor)
	a._actPriority = Actor.HERO_PRIO + 1
	a.act = function(this: any): boolean
		Actor.remove(this)

		local vis = self.vis
		if vis ~= nil and vis.parent ~= nil then
			J.Dungeon.level.customTiles:remove(self)
			local tw = Class.make(J.AlphaTweener, vis, 0, self.fadeDuration)
			tw.onComplete = function(tweener: any)
				J.AlphaTweener.onComplete(tweener)
				vis:killAndErase()
				tweener:killAndErase()
			end
			vis.parent:add(tw)
		end

		return true
	end
	Actor.addDelayed(a, self.fadeDelay)
end

function FadingTraps:remove()
	if self.vis ~= nil then
		self.vis:killAndErase()
	end
	J.Dungeon.level.customTiles:remove(self)
end

-- ---------- PrisonBossLevel.ExitVisual (public static) ----------

local ExitVisual = Class.new(PREFIX .. "ExitVisual", CustomTilemap)
PrisonBossLevel.ExitVisual = ExitVisual

function ExitVisual:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_EXIT

	self.tileW = 14
	self.tileH = 11
end

-- stylua: ignore
local exitRender = JArray.from({
	0, 0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
	1, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0,
	1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0,
	1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0,
	1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0,
	1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0,
	1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0,
	1, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 0,
	0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 1, 1, 0,
	0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0
})

function ExitVisual:create(): any
	local v = CustomTilemap.create(self)
	local data = self:mapSimpleImage(0, 0, TEX_WIDTH)
	for i = 0, data.length - 1 do
		if exitRender[i] == 0 then
			data[i] = -1
		end
	end
	v:map(data, self.tileW)
	return v
end

function ExitVisual:restoreFromBundle(bundle: any)
	CustomTilemap.restoreFromBundle(self, bundle)
	self.tileX = 11
	self.tileY = 10
	self.tileW = 14
	self.tileH = 11
end

-- ---------- PrisonBossLevel.ExitVisualWalls (public static) ----------

local ExitVisualWalls = Class.new(PREFIX .. "ExitVisualWalls", CustomTilemap)
PrisonBossLevel.ExitVisualWalls = ExitVisualWalls

function ExitVisualWalls:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_EXIT

	self.tileW = 14
	self.tileH = 22
end

-- stylua: ignore
local wallsRender = JArray.from({
	0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
	0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1,
	0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1,
	1, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1,
	0, 0, 0, 0, 0, 1, 1, 0, 0, 1, 1, 1, 1, 1,
	0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1
})

function ExitVisualWalls:create(): any
	local v = CustomTilemap.create(self)
	local data = self:mapSimpleImage(0, 10, TEX_WIDTH)
	for i = 0, data.length - 1 do
		if wallsRender[i] == 0 then
			data[i] = -1
		end
	end
	v:map(data, self.tileW)
	return v
end

function ExitVisualWalls:restoreFromBundle(bundle: any)
	CustomTilemap.restoreFromBundle(self, bundle)
	self.tileX = 11
	self.tileY = 10
	self.tileW = 14
	self.tileH = 22
end

return PrisonBossLevel
