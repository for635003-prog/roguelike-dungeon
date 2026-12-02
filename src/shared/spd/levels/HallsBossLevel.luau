-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/HallsBossLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested CenterPieceVisuals and CenterPieceWalls (CustomTilemaps). Their
-- private static layouts are module locals and their private updateState() a local function each,
-- as Java does not dispatch private methods. The anonymous WndOptions of activateTransition is a
-- WndOptions with its onSelect assigned on the instance (docs/PORTING.md section 3); its call to
-- HallsBossLevel.super.activateTransition is Level's. The Callbacks are functions.
--
-- Checked against the full dumps of tools/oracle/levelgen (floor 25) by
-- tests/spec/levelgen.spec.luau and by tests/spec/halls_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local Level = J.Level
local CustomTilemap = J.CustomTilemap
local HallsBossLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.HallsBossLevel", Level)

function HallsBossLevel:init()
	Level.init(self)
	self.color1 = 0x801500
	self.color2 = 0xa68521

	self.viewDistance = math.min(4, self.viewDistance)
end

local WIDTH = 32
local HEIGHT = 32

local ROOM_LEFT = WIDTH // 2 - 4
local ROOM_RIGHT = WIDTH // 2 + 4
local ROOM_TOP = 8
local ROOM_BOTTOM = ROOM_TOP + 8

function HallsBossLevel:playLevelMusic()
	local Music = J.Music
	local Assets = J.Assets
	local BossHealthBar = J.BossHealthBar
	if self.locked and BossHealthBar.isAssigned() then
		if BossHealthBar.isBleeding() then
			Music.INSTANCE:play(Assets.Music.HALLS_BOSS_FINALE, true)
		else
			Music.INSTANCE:play(Assets.Music.HALLS_BOSS, true)
		end
	--if exit isn't unlocked
	elseif self.map[self:exit()] ~= J.Terrain.EXIT or J.Statistics.amuletObtained then
		Music.INSTANCE:end_()
	else
		local HallsLevel = J.HallsLevel
		Music.INSTANCE:playTracks(HallsLevel.HALLS_TRACK_LIST, HallsLevel.HALLS_TRACK_CHANCES, false)
	end
end

function HallsBossLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_HALLS
end

function HallsBossLevel:waterTex(): string?
	return J.Assets.Environment.WATER_HALLS
end

function HallsBossLevel:build(): boolean
	local Painter, Terrain, Random, PathFinder = J.Painter, J.Terrain, J.Random, J.PathFinder
	local LevelTransition = J.LevelTransition

	self:setSize(WIDTH, HEIGHT)

	for i = 0, 4 do
		local top
		local bottom

		if i == 0 or i == 4 then
			top = Random.IntRange(ROOM_TOP - 1, ROOM_TOP + 3)
			bottom = Random.IntRange(ROOM_BOTTOM + 2, ROOM_BOTTOM + 6)
		elseif i == 1 or i == 3 then
			top = Random.IntRange(ROOM_TOP - 5, ROOM_TOP - 1)
			bottom = Random.IntRange(ROOM_BOTTOM + 6, ROOM_BOTTOM + 10)
		else
			top = Random.IntRange(ROOM_TOP - 6, ROOM_TOP - 3)
			bottom = Random.IntRange(ROOM_BOTTOM + 8, ROOM_BOTTOM + 12)
		end

		Painter.fill(self, 4 + i * 5, top, 5, bottom - top + 1, Terrain.EMPTY)

		if i == 2 then
			local entrance = (6 + i * 5) + (bottom - 1) * self:width()
			self.transitions:add(Class.make(LevelTransition, self, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
		end
	end

	local width = self:width()
	local exitCell = width // 2 + ((ROOM_TOP + 1) * width)
	local bossPos = exitCell + width * 3

	local patch = J.Patch.generate(width, self:height(), f32(0.20), 0, true)
	for i = 0, self:length() - 1 do
		if self.map[i] == Terrain.EMPTY and patch[i] then
			self.map[i] = if self:distance(i, bossPos) + Random.Int(5) >= 10
				then Terrain.REGION_DECO
				else Terrain.STATUE
		end
	end

	self.map[self:entrance()] = Terrain.ENTRANCE

	Painter.fill(self, ROOM_LEFT - 1, ROOM_TOP - 1, 11, 11, Terrain.EMPTY)

	patch = J.Patch.generate(width, self:height(), f32(0.30), 3, true)
	for i = 0, self:length() - 1 do
		local t = self.map[i]
		if (t == Terrain.EMPTY or t == Terrain.STATUE or t == Terrain.REGION_DECO) and patch[i] then
			self.map[i] = Terrain.WATER
		end
	end

	for i = 0, self:length() - 1 do
		if self.map[i] == Terrain.EMPTY and Random.Int(4) == 0 then
			self.map[i] = Terrain.EMPTY_DECO
		end
	end

	Painter.fill(self, ROOM_LEFT, ROOM_TOP, 9, 9, Terrain.EMPTY_SP)

	Painter.fill(self, ROOM_LEFT, ROOM_TOP, 9, 2, Terrain.WALL_DECO)
	Painter.fill(self, ROOM_LEFT, ROOM_BOTTOM - 1, 2, 2, Terrain.WALL_DECO)
	Painter.fill(self, ROOM_RIGHT - 1, ROOM_BOTTOM - 1, 2, 2, Terrain.WALL_DECO)

	Painter.fill(self, ROOM_LEFT + 3, ROOM_TOP + 2, 3, 4, Terrain.EMPTY)

	local exit = Class.make(LevelTransition, self, exitCell, LevelTransition.Type.REGULAR_EXIT)
	exit.top -= 1
	exit.left -= 1
	exit.right += 1
	self.transitions:add(exit)

	local vis = Class.make(HallsBossLevel.CenterPieceVisuals)
	vis:pos(ROOM_LEFT, ROOM_TOP + 1)
	self.customTiles:add(vis)

	vis = Class.make(HallsBossLevel.CenterPieceWalls)
	vis:pos(ROOM_LEFT, ROOM_TOP)
	self.customWalls:add(vis)

	for i = 0, self:length() - 1 do
		if self.map[i] == Terrain.REGION_DECO and Random.Int(2) == 0 then
			self.map[i] = Terrain.REGION_DECO_ALT
		end
	end

	--basic version of building flag maps for the pathfinder test
	for i = 0, self._length - 1 do
		self.passable[i] = bit32.band(Terrain.flags[self.map[i]], Terrain.PASSABLE) ~= 0
	end

	--ensures a path to the exit exists
	return PathFinder.getStep(self:entrance(), self:exit(), self.passable) ~= -1
end

function HallsBossLevel:createMobs() end

function HallsBossLevel:addRespawner(): any
	return nil
end

function HallsBossLevel:createItems()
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

function HallsBossLevel:randomRespawnCell(ch: any): number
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

function HallsBossLevel:occupyCell(ch: any)
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	if
		self.map[self:entrance()] == Terrain.ENTRANCE
		and self.map[self:exit()] ~= Terrain.EXIT
		and ch == Dungeon.hero
		and Dungeon.level:distance(ch.pos, self:entrance()) >= 2
	then
		self:seal()
	end

	Level.occupyCell(self, ch)
end

function HallsBossLevel:seal()
	local Dungeon, Terrain, Random, PathFinder, Actor = J.Dungeon, J.Terrain, J.Random, J.PathFinder, J.Actor
	Level.seal(self)
	J.Statistics.qualifiedForBossChallengeBadge = true
	local entrance = self:entrance()
	Level.set(entrance, Terrain.EMPTY_SP)
	J.GameScene.updateMap(entrance)
	J.CellEmitter.get(entrance):start(J.FlameParticle.FACTORY, f32(0.1), 10)

	Dungeon.observe()

	local boss = Class.make(J.YogDzewa)
	boss.pos = self:exit() + self._width * 3

	--push any char that is already here away
	if Actor.findChar(boss.pos) ~= nil then
		local candidates = Class.make(J.ArrayList)
		for _, i in PathFinder.NEIGHBOURS8 do
			if Actor.findChar(boss.pos + i) == nil then
				candidates:add(boss.pos + i)
			end
		end
		local ch = Actor.findChar(boss.pos)
		if not candidates:isEmpty() then
			ch.pos = Random.element(candidates)
		else
			ch.pos = boss.pos + 2 * self._width
		end
		Actor.add(Class.make(J.Pushing, ch, boss.pos, ch.pos))
	end

	J.GameScene.add(boss)
end

-- forward declarations of the custom tilemaps' private updateState()
local updateVisualsState: (any) -> ()
local updateWallsState: (any) -> ()

function HallsBossLevel:unseal()
	local Dungeon, Terrain, GameScene = J.Dungeon, J.Terrain, J.GameScene
	Level.unseal(self)
	Level.set(self:entrance(), Terrain.ENTRANCE)
	GameScene.updateMap(self:entrance())

	Level.set(self:exit(), Terrain.EXIT)
	GameScene.updateMap(self:exit())

	local CellEmitter, ShadowParticle = J.CellEmitter, J.ShadowParticle
	CellEmitter.get(self:exit() - 1):burst(ShadowParticle.UP, 25)
	CellEmitter.get(self:exit()):burst(ShadowParticle.UP, 100)
	CellEmitter.get(self:exit() + 1):burst(ShadowParticle.UP, 25)
	for _, t in self.customTiles do
		if Class.isA(t, HallsBossLevel.CenterPieceVisuals) then
			updateVisualsState(t)
		end
	end
	for _, t in self.customWalls do
		if Class.isA(t, HallsBossLevel.CenterPieceWalls) then
			updateWallsState(t)
		end
	end

	Dungeon.observe()

	J.Game.runOnRenderThread(function()
		local Music = J.Music
		Music.INSTANCE:fadeOut(5, function()
			Music.INSTANCE:play(J.Assets.Music.THEME_FINALE, true)
		end)
	end)
end

function HallsBossLevel:restoreFromBundle(bundle: any)
	Level.restoreFromBundle(self, bundle)
	for _, m in self.mobs do
		if Class.isA(m, J.YogDzewa) then
			m:updateVisibility(self)
		end
	end
end

function HallsBossLevel:activateTransition(hero: any, transition: any): boolean
	local Amulet, AscensionChallenge = J.Amulet, J.AscensionChallenge
	if
		transition.type == J.LevelTransition.Type.REGULAR_ENTRANCE
		and hero.belongings:getItem(Amulet) ~= nil
		and hero:buff(AscensionChallenge) == nil
	then
		J.Game.runOnRenderThread(function()
			local Messages = J.Messages
			local wnd = Class.make(
				J.WndOptions,
				Class.make(J.ItemSprite, J.ItemSpriteSheet.AMULET),
				Messages.get(Amulet, "ascent_title"),
				Messages.get(Amulet, "ascent_desc"),
				Messages.get(Amulet, "ascent_yes"),
				Messages.get(Amulet, "ascent_no")
			)
			wnd.onSelect = function(_wnd: any, index: number)
				if index == 0 then
					J.Buff.affect(hero, AscensionChallenge)
					J.Statistics.highestAscent = 25
					Level.activateTransition(self, hero, transition)
				end
			end
			J.GameScene.show(wnd)
		end)
		return false
	else
		return Level.activateTransition(self, hero, transition)
	end
end

function HallsBossLevel:tileName(tile: number): string
	local Terrain, Messages, HallsLevel = J.Terrain, J.Messages, J.HallsLevel
	if tile == Terrain.WATER then
		return Messages.get(HallsLevel, "water_name")
	elseif tile == Terrain.GRASS then
		return Messages.get(HallsLevel, "grass_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(HallsLevel, "high_grass_name")
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return Messages.get(HallsLevel, "statue_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(HallsLevel, "region_deco_name")
	else
		return Level.tileName(self, tile)
	end
end

function HallsBossLevel:tileDesc(tile: number): string
	local Terrain, Messages, HallsLevel = J.Terrain, J.Messages, J.HallsLevel
	if tile == Terrain.WATER then
		return Messages.get(HallsLevel, "water_desc")
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return Messages.get(HallsLevel, "statue_desc")
	elseif tile == Terrain.BOOKSHELF then
		return Messages.get(HallsLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(HallsLevel, "region_deco_desc")
	else
		return Level.tileDesc(self, tile)
	end
end

function HallsBossLevel:addVisuals(): any
	Level.addVisuals(self)
	J.HallsLevel.addHallsVisuals(self, self.visuals)
	return self.visuals
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.HallsBossLevel$"

-- ---------- HallsBossLevel.CenterPieceVisuals (public static, a CustomTilemap) ----------

local CenterPieceVisuals = Class.new(PREFIX .. "CenterPieceVisuals", CustomTilemap)
HallsBossLevel.CenterPieceVisuals = CenterPieceVisuals

function CenterPieceVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.HALLS_SP

	self.tileW = 9
	self.tileH = 8
end

-- stylua: ignore
local visualsMap = JArray.of(
	 8,  9, 10, 11, 11, 11, 12, 13, 14,
	16, 17, 18, 27, 19, 27, 20, 21, 22,
	24, 25, 26, 19, 19, 19, 28, 29, 30,
	24, 25, 26, 19, 19, 19, 28, 29, 30,
	24, 25, 26, 19, 19, 19, 28, 29, 30,
	24, 25, 34, 35, 35, 35, 34, 29, 30,
	40, 41, 36, 36, 36, 36, 36, 40, 41,
	48, 49, 36, 36, 36, 36, 36, 48, 49
)

function CenterPieceVisuals:create(): any
	local v = CustomTilemap.create(self)
	updateVisualsState(self)
	return v
end

function updateVisualsState(self: any)
	if self.vis ~= nil then
		local data = JArray.clone(visualsMap)
		local Dungeon = J.Dungeon
		if Dungeon.level.map[Dungeon.level:exit()] == J.Terrain.EXIT then
			data[4] = 19
			data[14] = 31
			data[12] = data[14]
		end
		self.vis:map(data, self.tileW)
	end
end

-- ---------- HallsBossLevel.CenterPieceWalls (public static, a CustomTilemap) ----------

local CenterPieceWalls = Class.new(PREFIX .. "CenterPieceWalls", CustomTilemap)
HallsBossLevel.CenterPieceWalls = CenterPieceWalls

function CenterPieceWalls:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.HALLS_SP

	self.tileW = 9
	self.tileH = 9
end

-- stylua: ignore
local wallsMap = JArray.of(
	-1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1,
	32, 33, -1, -1, -1, -1, -1, 32, 33,
	40, 41, -1, -1, -1, -1, -1, 40, 41
)

function CenterPieceWalls:create(): any
	local v = CustomTilemap.create(self)
	updateWallsState(self)
	return v
end

function updateWallsState(self: any)
	if self.vis ~= nil then
		local data = JArray.clone(wallsMap)
		local Dungeon = J.Dungeon
		if Dungeon.level.map[Dungeon.level:exit()] == J.Terrain.EXIT then
			data[3] = 1
			data[4] = 0
			data[5] = 2
			data[13] = 23
		end
		self.vis:map(data, self.tileW)
	end
end

return HallsBossLevel
