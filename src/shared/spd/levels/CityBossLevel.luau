-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/CityBossLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested CustomGroundVisuals, CustomTerrainVisuals and CustomWallVisuals
-- (CustomTilemaps). The private statics are module locals; the static Rects and the cells made from
-- them (throne, the pedestals, the doors) are made in __clinit, as the original's static
-- initializer makes them. The tilemaps' loops that step their index inside the body (`data[++i]`)
-- are while loops.
--
-- Checked against the full dumps of tools/oracle/levelgen (floor 20) by
-- tests/spec/levelgen.spec.luau and by tests/spec/city_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local Level = J.Level
local CustomTilemap = J.CustomTilemap
local CityBossLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.CityBossLevel", Level)

function CityBossLevel:init()
	Level.init(self)
	self.color1 = 0x4b6636
	self.color2 = 0xf2f2f2

	self.impShop = nil
end

local WIDTH = 15
local HEIGHT = 48

local entry: any, arena: any, end_: any
local bottomDoor: number, topDoor: number
local pedestals = JArray.new(4, 0)

function CityBossLevel.__clinit()
	local Rect = J.Rect
	entry = Class.make(Rect, 1, 37, 14, 48)
	arena = Class.make(Rect, 1, 25, 14, 38)
	end_ = Class.make(Rect, 0, 0, 15, 22)

	bottomDoor = 7 + (arena.bottom - 1) * 15
	topDoor = 7 + arena.top * 15

	local c = arena:center()
	CityBossLevel.throne = c.x + c.y * WIDTH
	pedestals[0] = c.x - 3 + (c.y - 3) * WIDTH
	pedestals[1] = c.x + 3 + (c.y - 3) * WIDTH
	pedestals[2] = c.x + 3 + (c.y + 3) * WIDTH
	pedestals[3] = c.x - 3 + (c.y + 3) * WIDTH
end

function CityBossLevel:playLevelMusic()
	local Music = J.Music
	local Assets = J.Assets
	if self.locked then
		if J.BossHealthBar.isBleeding() then
			Music.INSTANCE:play(Assets.Music.CITY_BOSS_FINALE, true)
		else
			Music.INSTANCE:play(Assets.Music.CITY_BOSS, true)
		end
	--if top door isn't unlocked
	elseif self.map[topDoor] == J.Terrain.LOCKED_DOOR then
		Music.INSTANCE:end_()
	else
		local CityLevel = J.CityLevel
		Music.INSTANCE:playTracks(CityLevel.CITY_TRACK_LIST, CityLevel.CITY_TRACK_CHANCES, false)
	end
end

function CityBossLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_CITY
end

function CityBossLevel:waterTex(): string?
	return J.Assets.Environment.WATER_CITY
end

local IMP_SHOP = "imp_shop"

-- private void spawnShop(), defined below
local spawnShop: (any) -> ()

function CityBossLevel:storeInBundle(bundle: any)
	Level.storeInBundle(self, bundle)
	bundle:put(IMP_SHOP, self.impShop)
end

function CityBossLevel:restoreFromBundle(bundle: any)
	Level.restoreFromBundle(self, bundle)
	self.impShop = bundle:get(IMP_SHOP)
	if self.map[topDoor] ~= J.Terrain.LOCKED_DOOR and J.Imp.Quest.earnedShop() and not self.impShop:shopSpawned() then
		spawnShop(self)
	end
end

function CityBossLevel:build(): boolean
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition

	self:setSize(WIDTH, HEIGHT)

	--entrance room
	Painter.fill(self, entry, Terrain.WALL)
	Painter.fill(self, entry, 1, Terrain.BOOKSHELF)
	Painter.fill(self, entry, 2, Terrain.EMPTY)

	Painter.fill(self, entry.left + 3, entry.top + 3, 1, 5, Terrain.BOOKSHELF)
	Painter.fill(self, entry.right - 4, entry.top + 3, 1, 5, Terrain.BOOKSHELF)

	Painter.set(self, entry.left + 5, entry.top + 1, Terrain.REGION_DECO)
	Painter.set(self, entry.left + 7, entry.top + 1, Terrain.REGION_DECO)

	local c = entry:center()

	Painter.fill(self, c.x - 1, c.y - 2, 3, 1, Terrain.STATUE)
	Painter.fill(self, c.x - 1, c.y, 3, 1, Terrain.STATUE)
	Painter.fill(self, c.x - 1, c.y + 2, 3, 1, Terrain.STATUE)
	Painter.fill(self, c.x, entry.top + 1, 1, 6, Terrain.CUSTOM_DECO_EMPTY)

	Painter.set(self, c.x, entry.top, Terrain.DOOR)

	local entrance = c.x + (c.y + 2) * self:width()
	Painter.set(self, entrance, Terrain.ENTRANCE)
	self.transitions:add(Class.make(LevelTransition, self, entrance, LevelTransition.Type.REGULAR_ENTRANCE))

	--DK's throne room
	Painter.fillDiamond(self, arena, 1, Terrain.EMPTY)

	Painter.fill(self, arena, 5, Terrain.CUSTOM_DECO_EMPTY)
	Painter.fill(self, arena, 6, Terrain.CUSTOM_DECO)

	c = arena:center()
	Painter.set(self, c.x - 3, c.y, Terrain.STATUE)
	Painter.set(self, c.x - 4, c.y, Terrain.STATUE)
	Painter.set(self, c.x + 3, c.y, Terrain.STATUE)
	Painter.set(self, c.x + 4, c.y, Terrain.STATUE)

	Painter.set(self, pedestals[0], Terrain.PEDESTAL)
	Painter.set(self, pedestals[1], Terrain.PEDESTAL)
	Painter.set(self, pedestals[2], Terrain.PEDESTAL)
	Painter.set(self, pedestals[3], Terrain.PEDESTAL)

	Painter.fill(self, c.x, c.y + 2, 1, 4, Terrain.CUSTOM_DECO_EMPTY)

	Painter.set(self, c.x, arena.top, Terrain.LOCKED_DOOR)

	--exit hallway
	Painter.fill(self, end_, Terrain.CHASM)
	Painter.fill(self, end_.left + 4, end_.top + 5, 7, 18, Terrain.EMPTY)
	Painter.fill(self, end_.left + 4, end_.top + 5, 7, 4, Terrain.EXIT)

	local exitCell = end_.left + 7 + (end_.top + 8) * self:width()
	local exit = Class.make(LevelTransition, self, exitCell, LevelTransition.Type.REGULAR_EXIT)
	exit:set(end_.left + 4, end_.top + 4, end_.left + 4 + 6, end_.top + 4 + 4)
	self.transitions:add(exit)

	local impShop = Class.make(J.ImpShopRoom)
	self.impShop = impShop
	impShop:set(end_.left + 3, end_.top + 12, end_.left + 11, end_.top + 20)
	Painter.set(self, impShop:center(), Terrain.PEDESTAL)

	Painter.set(self, impShop.left + 2, impShop.top, Terrain.STATUE)
	Painter.set(self, impShop.left + 6, impShop.top, Terrain.STATUE)

	Painter.fill(self, end_.left + 5, end_.bottom + 1, 5, 1, Terrain.EMPTY)
	Painter.fill(self, end_.left + 6, end_.bottom + 2, 3, 1, Terrain.EMPTY)

	impShop:paint(self)
	Class.make(J.CityPainter):paint(self, nil)

	--pillars last, no deco on these
	Painter.fill(self, end_.left + 1, end_.top + 2, 2, 2, Terrain.WALL)
	Painter.fill(self, end_.left + 1, end_.top + 7, 2, 2, Terrain.WALL)
	Painter.fill(self, end_.left + 1, end_.top + 12, 2, 2, Terrain.WALL)
	Painter.fill(self, end_.left + 1, end_.top + 17, 2, 2, Terrain.WALL)

	Painter.fill(self, end_.right - 3, end_.top + 2, 2, 2, Terrain.WALL)
	Painter.fill(self, end_.right - 3, end_.top + 7, 2, 2, Terrain.WALL)
	Painter.fill(self, end_.right - 3, end_.top + 12, 2, 2, Terrain.WALL)
	Painter.fill(self, end_.right - 3, end_.top + 17, 2, 2, Terrain.WALL)

	local customVisuals = Class.make(CityBossLevel.CustomGroundVisuals)
	customVisuals:setRect(0, 0, self:width(), self:height())
	self.customTiles:add(customVisuals)

	customVisuals = Class.make(CityBossLevel.CustomTerrainVisuals)
	customVisuals:setRect(0, 0, self:width(), self:height())
	self.customTerrain:add(customVisuals)

	customVisuals = Class.make(CityBossLevel.CustomWallVisuals)
	customVisuals:setRect(0, 0, self:width(), self:height())
	self.customWalls:add(customVisuals)

	return true
end

--returns a random pedestal that doesn't already have a summon inbound on it
function CityBossLevel:getSummoningPos(): number
	local king = self:getKing()
	local summons = king:buffs(J.DwarfKing.Summoning)
	local positions = Class.make(J.ArrayList)
	for _, pedestal in pedestals do
		local clear = true
		for _, s in summons do
			if s:getPos() == pedestal then
				clear = false
				break
			end
		end
		if clear then
			positions:add(pedestal)
		end
	end
	if positions:isEmpty() then
		return -1
	else
		return J.Random.element(positions)
	end
end

-- private Mob getKing()
function CityBossLevel:getKing(): any
	for _, m in self.mobs do
		if Class.isA(m, J.DwarfKing) then
			return m
		end
	end
	return nil
end

function CityBossLevel:createMobs() end

function CityBossLevel:addRespawner(): any
	return nil
end

function CityBossLevel:createItems()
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

function CityBossLevel:randomRespawnCell(ch: any): number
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

function CityBossLevel:invalidHeroPos(tile: number): boolean
	--hero cannot be above top door if it is locked
	if self.map[topDoor] == J.Terrain.LOCKED_DOOR and tile <= topDoor then
		return true
	end
	return Level.invalidHeroPos(self, tile)
end

function CityBossLevel:occupyCell(ch: any)
	local Terrain = J.Terrain
	if
		self.map[bottomDoor] ~= Terrain.LOCKED_DOOR
		and self.map[topDoor] == Terrain.LOCKED_DOOR
		and ch.pos < bottomDoor
		and ch == J.Dungeon.hero
	then
		self:seal()
	end

	Level.occupyCell(self, ch)
end

function CityBossLevel:seal()
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	Level.seal(self)
	J.Statistics.qualifiedForBossChallengeBadge = true

	--moves intelligent allies with the hero, preferring closer pos to entrance door
	local doorPos = self:pointToCell(Class.make(J.Point, arena.left + arena:width() // 2, arena.bottom))
	local Mob = J.Mob
	Mob.holdAllies(self, doorPos)
	Mob.restoreAllies(self, Dungeon.hero.pos, doorPos)

	local boss = Class.make(J.DwarfKing)
	boss.state = boss.WANDERING
	boss.pos = self:pointToCell(arena:center())
	J.GameScene.add(boss)
	boss:beckon(Dungeon.hero.pos)

	if self.heroFOV[boss.pos] then
		boss:notice()
		boss.sprite:alpha(0)
		boss.sprite.parent:add(Class.make(J.AlphaTweener, boss.sprite, 1, f32(0.1)))
	end

	Level.set(bottomDoor, Terrain.LOCKED_DOOR)
	J.GameScene.updateMap(bottomDoor)
	Dungeon.observe()

	local h = self.heaps:get(bottomDoor)
	if h ~= nil then
		for _, i in h.items do
			self:drop(i, bottomDoor - self:width()).sprite:drop(bottomDoor)
		end
		h:destroy()
	end

	J.Game.runOnRenderThread(function()
		J.Music.INSTANCE:play(J.Assets.Music.CITY_BOSS, true)
	end)
end

function CityBossLevel:unseal()
	local Terrain = J.Terrain
	Level.unseal(self)

	Level.set(bottomDoor, Terrain.DOOR)
	J.GameScene.updateMap(bottomDoor)

	Level.set(topDoor, Terrain.DOOR)
	J.GameScene.updateMap(topDoor)

	if J.Imp.Quest.earnedShop() then
		spawnShop(self)
	end
	J.Dungeon.observe()

	J.Game.runOnRenderThread(function()
		local Music = J.Music
		Music.INSTANCE:fadeOut(5, function()
			Music.INSTANCE:end_()
		end)
	end)
end

function spawnShop(self: any)
	local impShop = self.impShop
	while impShop:spacesNeeded() >= 7 * (impShop:height() - 2) do
		impShop.bottom += 1
	end
	impShop:spawnShop(self)
end

function CityBossLevel:tileName(tile: number): string
	local Terrain, Messages, CityLevel = J.Terrain, J.Messages, J.CityLevel
	if tile == Terrain.WATER then
		return Messages.get(CityLevel, "water_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CityLevel, "high_grass_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CityLevel, "region_deco_name")
	else
		return Level.tileName(self, tile)
	end
end

function CityBossLevel:tileDesc(tile: number): string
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
		return Level.tileDesc(self, tile)
	end
end

function CityBossLevel:addVisuals(): any
	Level.addVisuals(self)
	J.CityLevel.addCityVisuals(self, self.visuals)
	return self.visuals
end

function CityBossLevel:addWallVisuals(): any
	Level.addWallVisuals(self)
	J.CityLevel.addCityWallVisuals(self, self.wallVisuals)
	return self.wallVisuals
end

-- Messages.get(HallsLevel.class, key): HallsLevel belongs to the halls package. Until it lands, the
-- key is looked up as Java looks it up, from HallsLevel's own key down its superclasses
-- (RegularLevel, then Level).
local function hallsLevelText(key: string): string
	local Messages = J.Messages
	local HallsLevel = J.HallsLevel
	return Messages.get(HallsLevel, key)
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.CityBossLevel$"

-- ---------- CityBossLevel.CustomGroundVisuals (public static, a CustomTilemap) ----------

local CustomGroundVisuals = Class.new(PREFIX .. "CustomGroundVisuals", CustomTilemap)
CityBossLevel.CustomGroundVisuals = CustomGroundVisuals

local STAIR_ROWS = 7

function CustomGroundVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_BOSS
	self.tileW = 15
	self.tileH = 48
end

function CustomGroundVisuals:create(): any
	local Terrain = J.Terrain
	local v = CustomTilemap.create(self)
	local tileW, tileH = self.tileW, self.tileH
	local data = JArray.new(tileW * tileH, 0)

	local map = J.Dungeon.level.map

	local stairsTop = -1

	--upper part of the level, mostly demon halls tiles
	local i = tileW
	while i < tileW * 22 do
		if map[i] == Terrain.EXIT and stairsTop == -1 then
			stairsTop = i
		end

		--pillars
		if map[i] == Terrain.WALL and map[i - tileW] == Terrain.CHASM then
			data[i] = 13 * 8 + 6
			i += 1
			data[i] = 13 * 8 + 7
		elseif map[i] == Terrain.WALL and map[i - tileW] == Terrain.WALL then
			data[i] = 14 * 8 + 6
			i += 1
			data[i] = 14 * 8 + 7
		elseif i > tileW and map[i] == Terrain.CHASM and map[i - tileW] == Terrain.WALL then
			data[i] = 15 * 8 + 6
			i += 1
			data[i] = 15 * 8 + 7

		--imp's pedestal
		elseif map[i] == Terrain.PEDESTAL then
			data[i] = 12 * 8 + 5

		--skull piles
		elseif map[i] == Terrain.STATUE then
			data[i] = 15 * 8 + 5

		--ground tiles
		elseif
			map[i] == Terrain.EMPTY
			or map[i] == Terrain.EMPTY_DECO
			or map[i] == Terrain.EMBERS
			or map[i] == Terrain.GRASS
			or map[i] == Terrain.HIGH_GRASS
			or map[i] == Terrain.FURROWED_GRASS
		then
			--final ground stiching with city tiles
			if i // tileW == 21 then
				data[i] = 11 * 8 + 0
				for k = 1, 6 do
					i += 1
					data[i] = 11 * 8 + k
				end
			else
				--regular ground tiles
				if map[i - 1] == Terrain.CHASM then
					data[i] = 12 * 8 + 1
				elseif map[i + 1] == Terrain.CHASM then
					data[i] = 12 * 8 + 3
				elseif map[i] == Terrain.EMPTY_DECO then
					data[i] = 12 * 8 + 4
				else
					data[i] = 12 * 8 + 2
				end
			end

		--otherwise no tile here
		else
			data[i] = -1
		end
		i += 1
	end

	--custom for stairs
	for r = 0, STAIR_ROWS - 1 do
		for j = 0, 6 do
			data[stairsTop + j] = (r + 4) * 8 + j
		end
		stairsTop += tileW
	end

	--lower part: statues, pedestals, and carpets
	i = tileW * 22
	while i < tileW * tileH do
		--pedestal spawners
		if map[i] == Terrain.PEDESTAL then
			data[i] = 13 * 8 + 4

		--statues
		elseif map[i] == Terrain.STATUE then
			--throne statues
			if i < tileW * 32 then
				--facing left
				if i % tileW > 7 then
					data[i] = 10 * 8 + 7

					i += 1
					data[i] = 11 * 8 + 7
				else
					data[i] = 8 * 8 + 7
					i += 1
					data[i] = 9 * 8 + 7
				end
			else
				--regular statues facing left
				if i % tileW > 7 then
					data[i] = 15 * 8 + 4
				else
					data[i] = -1
				end
			end

		--carpet tiles, uses both terrain types for compatibility with pre-v4.0 saves
		elseif map[i] == Terrain.CUSTOM_DECO_EMPTY or map[i] == Terrain.EMPTY_SP then
			--top row of DK's throne
			if
				(map[i + 1] == Terrain.CUSTOM_DECO_EMPTY and map[i + tileW] == Terrain.CUSTOM_DECO_EMPTY)
				or (map[i + 1] == Terrain.EMPTY_SP and map[i + tileW] == Terrain.EMPTY_SP)
			then
				data[i] = 13 * 8 + 1
				i += 1
				data[i] = 13 * 8 + 2
				i += 1
				data[i] = 13 * 8 + 3

			--mid row of DK's throne
			elseif map[i + 1] == Terrain.CUSTOM_DECO then
				data[i] = 14 * 8 + 1
				i += 1
				data[i] = 14 * 8 + 2
				i += 1
				data[i] = 14 * 8 + 3

			--bottom row of DK's throne
			elseif
				(map[i + 1] == Terrain.CUSTOM_DECO_EMPTY and map[i - tileW] == Terrain.CUSTOM_DECO_EMPTY)
				or (map[i + 1] == Terrain.EMPTY_SP and map[i - tileW] == Terrain.EMPTY_SP)
			then
				data[i] = 15 * 8 + 1
				i += 1
				data[i] = 15 * 8 + 2
				i += 1
				data[i] = 15 * 8 + 3

			--otherwise entrance carpets
			elseif
				(map[i - tileW] ~= Terrain.CUSTOM_DECO_EMPTY and map[i - tileW] ~= Terrain.EMPTY_SP)
				or map[i - 2 * tileW] == Terrain.CUSTOM_DECO
			then
				data[i] = 13 * 8 + 0
			elseif map[i + tileW] ~= Terrain.CUSTOM_DECO_EMPTY and map[i + tileW] ~= Terrain.EMPTY_SP then
				data[i] = 15 * 8 + 0
			else
				data[i] = 14 * 8 + 0
			end

		--otherwise no tile here
		else
			data[i] = -1
		end
		i += 1
	end

	v:map(data, tileW)
	return v
end

function CustomGroundVisuals:allowWater(tileX: number, tileY: number): boolean
	if CustomTilemap.allowWater(self, tileX, tileY) then
		return true
	else
		--allow curtain tails
		local Terrain = J.Terrain
		local tileW = self.tileW
		local i = tileX + tileY * tileW
		local map = J.Dungeon.level.map
		return i > tileW * 32
			and (map[i] == Terrain.EMPTY or map[i] == Terrain.EMPTY_DECO)
			and map[i - tileW] == Terrain.WALL_DECO
	end
end

function CustomGroundVisuals:name(tileX: number, tileY: number): string?
	local Terrain, Messages, level = J.Terrain, J.Messages, J.Dungeon.level
	local cell = (self.tileX + tileX) + (self.tileY + tileY) * self.tileW

	--demon halls tiles
	if cell < level._width * 22 then
		if level.map[cell] == Terrain.STATUE then
			return hallsLevelText("statue_name")
		end

	--DK arena tiles
	else
		if level.map[cell] == Terrain.CUSTOM_DECO then
			return Messages.get(CityBossLevel, "throne_name")
		elseif level.map[cell] == Terrain.PEDESTAL then
			return Messages.get(CityBossLevel, "summoning_name")
		end
	end

	return CustomTilemap.name(self, tileX, tileY)
end

function CustomGroundVisuals:desc(tileX: number, tileY: number): string?
	local Terrain, Messages, level = J.Terrain, J.Messages, J.Dungeon.level
	local cell = (self.tileX + tileX) + (self.tileY + tileY) * self.tileW

	--demon halls tiles
	if cell < level._width * 22 then
		if level.map[cell] == Terrain.EXIT then
			return hallsLevelText("exit_desc")
		elseif level.map[cell] == Terrain.STATUE then
			return hallsLevelText("statue_desc")
		elseif level.map[cell] == Terrain.EMPTY_DECO then
			return ""
		end

	--DK arena tiles
	else
		if level.map[cell] == Terrain.CUSTOM_DECO then
			return Messages.get(CityBossLevel, "throne_desc")
		elseif level.map[cell] == Terrain.PEDESTAL then
			return Messages.get(CityBossLevel, "summoning_desc")
		end
	end

	return CustomTilemap.desc(self, tileX, tileY)
end

-- ---------- CityBossLevel.CustomTerrainVisuals (public static, a CustomTilemap) ----------

local CustomTerrainVisuals = Class.new(PREFIX .. "CustomTerrainVisuals", CustomTilemap)
CityBossLevel.CustomTerrainVisuals = CustomTerrainVisuals

function CustomTerrainVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_BOSS
	self.tileW = 15
	self.tileH = 48
end

function CustomTerrainVisuals:create(): any
	local Terrain = J.Terrain
	local v = CustomTilemap.create(self)
	local tileW, tileH = self.tileW, self.tileH
	local data = JArray.new(tileW * tileH, 0)
	local map = J.Dungeon.level.map

	--upper part of the level, skull statues
	for i = tileW, tileW * 22 - 1 do
		if map[i] == Terrain.STATUE then
			data[i] = 15 * 8 + 5
		else
			data[i] = -1
		end
	end

	--lower part: statues and banners
	local i = tileW * 22
	while i < tileW * tileH do
		if map[i] == Terrain.STATUE then
			--throne statues
			if i < tileW * 32 then
				--facing left
				if i % tileW > 7 then
					data[i] = 10 * 8 + 7

					i += 1
					data[i] = 11 * 8 + 7
				else
					data[i] = 8 * 8 + 7
					i += 1
					data[i] = 9 * 8 + 7
				end
			else
				--regular statues facing left
				if i % tileW > 7 then
					data[i] = 15 * 8 + 4
				else
					data[i] = -1
				end
			end

		--banners along walls
		elseif i < tileW * 32 and map[i] == Terrain.WALL_DECO and map[i + tileW] ~= Terrain.WALL then
			data[i] = 6 * 8 + 7
		elseif
			i < tileW * 32
			and (map[i] == Terrain.EMPTY or map[i] == Terrain.EMPTY_DECO)
			and map[i - tileW] == Terrain.WALL_DECO
		then
			data[i] = 7 * 8 + 7

		--otherwise no tile here
		else
			data[i] = -1
		end
		i += 1
	end

	v:map(data, tileW)
	return v
end

function CustomTerrainVisuals:image(_tileX: number, _tileY: number): any
	return nil
end

-- ---------- CityBossLevel.CustomWallVisuals (public static, a CustomTilemap) ----------

local CustomWallVisuals = Class.new(PREFIX .. "CustomWallVisuals", CustomTilemap)
CityBossLevel.CustomWallVisuals = CustomWallVisuals

function CustomWallVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CITY_BOSS
	self.tileW = 15
	self.tileH = 48
end

function CustomWallVisuals:create(): any
	local Terrain = J.Terrain
	local v = CustomTilemap.create(self)
	local tileW, tileH = self.tileW, self.tileH
	local data = JArray.new(tileW * tileH, 0)

	local map = J.Dungeon.level.map

	local shadowTop = -1

	--upper part of the level, mostly demon halls tiles
	local i = tileW
	while i < tileW * 21 do
		if map[i] == Terrain.EXIT and shadowTop == -1 then
			shadowTop = i - tileW * 4
		end

		--pillars
		if map[i] == Terrain.CHASM and map[i + tileW] == Terrain.WALL then
			data[i] = 12 * 8 + 6
			i += 1
			data[i] = 12 * 8 + 7
		elseif map[i] == Terrain.WALL and map[i - tileW] == Terrain.CHASM then
			data[i] = 13 * 8 + 6
			i += 1
			data[i] = 13 * 8 + 7

		--skull tops
		elseif map[i + tileW] == Terrain.STATUE then
			data[i] = 14 * 8 + 5

		--otherwise no tile here
		else
			data[i] = -1
		end
		i += 1
	end

	--custom shadow  for stairs
	for r = 0, 7 do
		if r < 4 then
			data[shadowTop] = r * 8 + 0
			for k = 1, 6 do
				data[shadowTop + k] = r * 8 + 1
			end
			data[shadowTop + 7] = r * 8 + 2
		else
			local j = r - 4
			data[shadowTop] = j * 8 + 3
			for k = 1, 6 do
				data[shadowTop + k] = j * 8 + 4
			end
			data[shadowTop + 7] = j * 8 + 5
		end

		shadowTop += tileW
	end

	--lower part. Statues and DK's throne
	for k = tileW * 21, tileW * tileH - 1 do
		--Statues that need to face left instead of right
		if map[k] == Terrain.STATUE and k % tileW > 7 then
			data[k - tileW] = 14 * 8 + 4
		elseif map[k] == Terrain.CUSTOM_DECO then
			data[k - tileW] = 13 * 8 + 5
		end

		--always no tile here (as the above statements are modifying previous tiles)
		data[k] = -1
	end

	v:map(data, tileW)
	return v
end

return CityBossLevel
