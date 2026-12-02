-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/MiningLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested BorderTopDarken and BorderWallsDarken (CustomTilemaps): the
-- Blacksmith quest's mining level, branch 1 of depths 11 to 14. The anonymous WndOptions of
-- activateTransition is a WndOptions with its onSelect assigned on the instance (docs/PORTING.md
-- section 3), as CavesLevel does it. Checked against the full dumps of tools/oracle/levelgen (the
-- mining level) by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local CavesLevel = J.CavesLevel
local CustomTilemap = J.CustomTilemap
local MiningLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.MiningLevel", CavesLevel)

function MiningLevel:tilesTex(): string?
	local Quest = J.Blacksmith.Quest
	local Environment = J.Assets.Environment
	local t = Quest.Type()
	if t == Quest.CRYSTAL then
		return Environment.TILES_CAVES_CRYSTAL
	elseif t == Quest.GNOLL then
		return Environment.TILES_CAVES_GNOLL
	end
	return Environment.TILES_CAVES
end

function MiningLevel:playLevelMusic()
	J.Music.INSTANCE:play(J.Assets.Music.CAVES_TENSE, true)
end

function MiningLevel:initRooms(): any
	local initRooms = Class.make(J.ArrayList)
	self.roomEntrance = Class.make(J.MineEntrance)
	initRooms:add(self.roomEntrance)

	--spawns 1 giant, 3 large, 6-8 small, and 2 secret cave rooms
	local s
	s = Class.make(J.MineGiantRoom)
	s:setSizeCat()
	initRooms:add(s)

	local rooms = 3
	for _ = 0, rooms - 1 do
		s = Class.make(J.MineLargeRoom)
		s:setSizeCat()
		initRooms:add(s)
	end

	rooms = J.Random.NormalIntRange(6, 8)
	for _ = 0, rooms - 1 do
		s = Class.make(J.MineSmallRoom)
		s:setSizeCat()
		initRooms:add(s)
	end

	rooms = 2
	for _ = 0, rooms - 1 do
		initRooms:add(Class.make(J.MineSecretRoom))
	end

	return initRooms
end

function MiningLevel:builder(): any
	return Class.make(J.FigureEightBuilder)
		:setPathLength(f32(0.8), J.JArray.of(1))
		:setTunnelLength(J.JArray.of(1), J.JArray.of(1))
end

function MiningLevel:build(): boolean
	if CavesLevel.build(self) then
		local vis = Class.make(MiningLevel.BorderTopDarken)
		vis:setRect(0, 0, self._width, 1)
		self.customTiles:add(vis)

		vis = Class.make(MiningLevel.BorderWallsDarken)
		vis:setRect(0, 0, self._width, self._height)
		self.customWalls:add(vis)

		return true
	end
	return false
end

function MiningLevel:painter(): any
	local Quest = J.Blacksmith.Quest
	return Class.make(J.MiningLevelPainter)
		:setGold(J.Random.NormalIntRange(45, 47))
		:setWater(if Quest.Type() == Quest.FUNGI then f32(0.1) else f32(0.35), 6)
		:setGrass(if Quest.Type() == Quest.FUNGI then f32(0.65) else f32(0.10), 3)
end

function MiningLevel:mobLimit(): number
	--1 fewer than usual
	return CavesLevel.mobLimit(self) - 1
end

function MiningLevel:createMob(): any
	local Quest = J.Blacksmith.Quest
	local t = Quest.Type()
	if t == Quest.CRYSTAL then
		return Class.make(J.CrystalWisp)
	elseif t == Quest.GNOLL then
		return Class.make(J.GnollGuard)
	elseif t == Quest.FUNGI then
		return Class.make(J.FungalSpinner)
	end
	return Class.make(J.Bat)
end

function MiningLevel:rollForChampion(_m: any)
	--no champions on this level
end

function MiningLevel:respawnCooldown(): number
	--normal enemies respawn much more slowly here
	return 3 * J.Level.TIME_TO_RESPAWN
end

-- the same cut of high grass at a drop cell, written out four times in the original
local function cutGrass(self: any, cell: number)
	local Terrain = J.Terrain
	if self.map[cell] == Terrain.HIGH_GRASS or self.map[cell] == Terrain.FURROWED_GRASS then
		self.map[cell] = Terrain.GRASS
		self.losBlocking[cell] = false
	end
end

function MiningLevel:createItems()
	local Random, Generator, Quest = J.Random, J.Generator, J.Blacksmith.Quest
	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		local cell = self:randomDropCell()
		cutGrass(self, cell)
		for _, i in bonesItems do
			self:drop(i, cell):setHauntedIfCursed().type = J.Heap.Type.REMAINS
		end
	end
	Random.popGenerator()

	local cell = self:randomDropCell()
	cutGrass(self, cell)
	self:drop(Generator.randomUsingDefaults(Generator.Category.FOOD), cell)
	if Quest.Type() == Quest.GNOLL then
		--drop a second ration for the gnoll quest type, more mining required!
		cell = self:randomDropCell()
		cutGrass(self, cell)
		self:drop(Generator.randomUsingDefaults(Generator.Category.FOOD), cell)
	end

	if J.Dungeon.isChallenged(J.Challenges.DARKNESS) then
		cell = self:randomDropCell()
		cutGrass(self, cell)
		self:drop(Class.make(J.Torch), cell)
	end
end

-- randomDropCell() is overridden; randomDropCell(Class) is RegularLevel's, one function in the port
function MiningLevel:randomDropCell(roomType: any?): number
	if roomType ~= nil then
		return CavesLevel.randomDropCell(self, roomType)
	end
	--avoid placing random items next to hazards
	return CavesLevel.randomDropCell(self, J.MineSmallRoom)
end

function MiningLevel:tileName(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
	if tile == Terrain.MINE_CRYSTAL then
		return Messages.get(MiningLevel, "crystal_name")
	elseif tile == Terrain.MINE_BOULDER then
		return Messages.get(MiningLevel, "boulder_name")
	end
	return CavesLevel.tileName(self, tile)
end

function MiningLevel:activateTransition(hero: any, transition: any): boolean
	local Blacksmith = J.Blacksmith
	local Quest = Blacksmith.Quest
	if transition.type == J.LevelTransition.Type.BRANCH_ENTRANCE and not Quest.completed() then
		local Messages, GameScene = J.Messages, J.GameScene
		if hero.belongings:getItem(J.Pickaxe) == nil then
			J.Game.runOnRenderThread(function()
				GameScene.show(
					Class.make(
						J.WndTitledMessage,
						Class.make(J.BlacksmithSprite),
						Messages.titleCase(Messages.get(Blacksmith, "name")),
						Messages.get(Blacksmith, "lost_pick")
					)
				)
			end)
			return false
		end

		local warnText
		local gold = hero.belongings:getItem(J.DarkGold)
		local goldAmount = if gold == nil then 0 else gold:quantity()
		if goldAmount < 10 then
			warnText = Messages.get(Blacksmith, "exit_warn_none")
		elseif goldAmount < 20 then
			warnText = Messages.get(Blacksmith, "exit_warn_low")
		elseif goldAmount < 30 then
			warnText = Messages.get(Blacksmith, "exit_warn_med")
		elseif goldAmount < 40 then
			warnText = Messages.get(Blacksmith, "exit_warn_high")
		else
			warnText = Messages.get(Blacksmith, "exit_warn_full")
		end

		if not Quest.bossBeaten() then
			local t = Quest.Type()
			if t == Quest.CRYSTAL then
				warnText ..= "\n\n" .. Messages.get(Blacksmith, "exit_warn_crystal")
			elseif t == Quest.GNOLL then
				warnText ..= "\n\n" .. Messages.get(Blacksmith, "exit_warn_gnoll")
			elseif t == Quest.FUNGI then
				warnText ..= "\n\n" .. Messages.get(Blacksmith, "exit_warn_fungi")
			end
		end

		local finalWarnText = warnText
		J.Game.runOnRenderThread(function()
			local wnd = Class.make(
				J.WndOptions,
				Class.make(J.BlacksmithSprite),
				Messages.titleCase(Messages.get(Blacksmith, "name")),
				finalWarnText,
				Messages.get(Blacksmith, "exit_yes"),
				Messages.get(Blacksmith, "exit_no")
			)
			wnd.onSelect = function(_wnd: any, index: number)
				if index == 0 then
					Quest.complete()
					CavesLevel.activateTransition(self, hero, transition)
				end
			end
			GameScene.show(wnd)
		end)
		return false
	else
		return CavesLevel.activateTransition(self, hero, transition)
	end
end

function MiningLevel:tileDesc(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
	if tile == Terrain.WALL then
		return Messages.get(MiningLevel, "wall_desc")
	elseif tile == Terrain.WALL_DECO then
		return CavesLevel.tileDesc(self, tile) .. "\n\n" .. Messages.get(MiningLevel, "gold_extra_desc")
	elseif tile == Terrain.MINE_CRYSTAL then
		return Messages.get(MiningLevel, "crystal_desc")
	elseif tile == Terrain.MINE_BOULDER then
		return Messages.get(MiningLevel, "boulder_desc")
	elseif tile == Terrain.BARRICADE then
		return Messages.get(MiningLevel, "barricade_desc")
	end
	return CavesLevel.tileDesc(self, tile)
end

function MiningLevel:addVisuals(): any
	CavesLevel.addVisuals(self)
	self.visuals:clear() --we re-add these in wall visuals
	return self.visuals
end

function MiningLevel:addWallVisuals(): any
	CavesLevel.addWallVisuals(self)
	CavesLevel.addCavesVisuals(self, self.wallVisuals, true)
	return self.wallVisuals
end

function MiningLevel:invalidHeroPos(_tile: number): boolean
	return false --solid tiles are fine for hero to be in here
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.MiningLevel$"

-- ---------- MiningLevel.BorderTopDarken (public static, a CustomTilemap) ----------

local BorderTopDarken = Class.new(PREFIX .. "BorderTopDarken", CustomTilemap)
MiningLevel.BorderTopDarken = BorderTopDarken

function BorderTopDarken:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_QUEST
end

function BorderTopDarken:create(): any
	local v = CustomTilemap.create(self)
	local data = J.JArray.new(self.tileW * self.tileH, 1)
	v:map(data, self.tileW)
	return v
end

function BorderTopDarken:image(_tileX: number, _tileY: number): any
	return nil
end

-- ---------- MiningLevel.BorderWallsDarken (public static, a CustomTilemap) ----------

local BorderWallsDarken = Class.new(PREFIX .. "BorderWallsDarken", CustomTilemap)
MiningLevel.BorderWallsDarken = BorderWallsDarken

function BorderWallsDarken:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_QUEST
end

function BorderWallsDarken:create(): any
	local v = CustomTilemap.create(self)
	local tileW = self.tileW
	local data = J.JArray.new(tileW * self.tileH, 0)
	for i = 0, data.length - 1 do
		if i % tileW == 0 or i % tileW == tileW - 1 then
			data[i] = 1
		elseif i + 2 * tileW > data.length then
			data[i] = 2
		else
			data[i] = -1
		end
	end
	v:map(data, tileW)
	return v
end

function BorderWallsDarken:image(_tileX: number, _tileY: number): any
	return nil
end

return MiningLevel
