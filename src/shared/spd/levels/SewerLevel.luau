-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/SewerLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Sink and WaterParticle (SewerLevel.Sink,
-- SewerLevel.WaterParticle). Sink's field `pos` (the cell) is `_pos`: Emitter has a method pos()
-- (docs/PORTING.md section 3).
--
-- Checked against the full dumps of tools/oracle/levelgen by tests/spec/levelgen.spec.luau and
-- against its rooms mode by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local f32 = J.Jm.f32

local RegularLevel = J.RegularLevel
local SewerLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel", RegularLevel)

function SewerLevel:init()
	RegularLevel.init(self)
	self.color1 = 0x48763c
	self.color2 = 0x59994a
end

function SewerLevel.__clinit()
	local Music = J.Assets.Music
	SewerLevel.SEWER_TRACK_LIST =
		JArray.of(Music.SEWERS_1, Music.SEWERS_2, Music.SEWERS_2, Music.SEWERS_1, Music.SEWERS_3, Music.SEWERS_3)
end
SewerLevel.SEWER_TRACK_CHANCES = JArray.of(1, 1, 0.5, 0.25, 1, 0.5)

function SewerLevel:playLevelMusic()
	local Statistics = J.Statistics
	local Music = J.Music
	local Assets = J.Assets
	if J.Ghost.Quest.active() or Statistics.amuletObtained then
		if Statistics.amuletObtained and J.Dungeon.depth == 1 then
			Music.INSTANCE:play(Assets.Music.THEME_FINALE, true)
		else
			Music.INSTANCE:play(Assets.Music.SEWERS_TENSE, true)
		end
	else
		Music.INSTANCE:playTracks(SewerLevel.SEWER_TRACK_LIST, SewerLevel.SEWER_TRACK_CHANCES, false)
	end
end

function SewerLevel:standardRooms(forceMax: boolean): number
	if forceMax then
		return 6
	end
	--4 to 6, average 5
	return 4 + J.Random.chances(JArray.of(1, 3, 1))
end

function SewerLevel:specialRooms(forceMax: boolean): number
	if forceMax then
		return 2
	end
	--1 to 2, average 1.8
	return 1 + J.Random.chances(JArray.of(1, 4))
end

function SewerLevel:painter(): any
	local Feeling = J.Level.Feeling
	return Class.make(J.SewerPainter)
		:setWater(if self.feeling == Feeling.WATER then f32(0.85) else f32(0.30), 5)
		:setGrass(if self.feeling == Feeling.GRASS then f32(0.80) else f32(0.20), 4)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function SewerLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_SEWERS
end

function SewerLevel:waterTex(): string?
	return J.Assets.Environment.WATER_SEWERS
end

function SewerLevel:trapClasses(): any
	return if J.Dungeon.depth == 1
		then JArray.of(J.WornDartTrap)
		else JArray.of(
			J.ChillingTrap,
			J.ShockingTrap,
			J.ToxicTrap,
			J.WornDartTrap,
			J.AlarmTrap,
			J.OozeTrap,
			J.ConfusionTrap,
			J.FlockTrap,
			J.SummoningTrap,
			J.TeleportationTrap,
			J.GatewayTrap
		)
end

function SewerLevel:trapChances(): any
	return if J.Dungeon.depth == 1 then JArray.of(1) else JArray.of(4, 4, 4, 4, 2, 2, 1, 1, 1, 1, 1)
end

function SewerLevel:createMobs()
	J.Ghost.Quest.spawn(self, self.roomExit)
	RegularLevel.createMobs(self)
end

function SewerLevel:activateTransition(hero: any, transition: any): boolean
	local Game = J.Game
	if transition.type == J.LevelTransition.Type.SURFACE then
		if hero.belongings:getItem(J.Amulet) == nil then
			Game.runOnRenderThread(function()
				J.GameScene.show(Class.make(J.WndMessage, J.Messages.get(hero, "leave")))
			end)
			return false
		else
			J.Statistics.ascended = true
			Game.switchScene(J.SurfaceScene, {
				beforeCreate = function() end,
				afterCreate = function()
					local Dungeon = J.Dungeon
					local Badges = J.Badges
					Badges.validateHappyEnd()
					Dungeon.win(J.Amulet)
					Dungeon.deleteGame(J.GamesInProgress.curSlot, true)
					Badges.saveGlobal()
				end,
			})
			return true
		end
	else
		return RegularLevel.activateTransition(self, hero, transition)
	end
end

function SewerLevel:addVisuals(): any
	RegularLevel.addVisuals(self)
	SewerLevel.addSewerVisuals(self, self.visuals)
	return self.visuals
end

function SewerLevel:buildFlagMaps()
	RegularLevel.buildFlagMaps(self)
	local Terrain = J.Terrain
	for i = 0, self:length() - 1 do
		if self.map[i] == Terrain.REGION_DECO or self.map[i] == Terrain.REGION_DECO_ALT then
			self.flamable[i] = true
		end
	end
end

function SewerLevel:destroy(pos: number)
	local Terrain = J.Terrain
	local Splash = J.Splash
	--if we're burning  sewers barrels
	local terr = self.map[pos]
	if terr == Terrain.REGION_DECO then
		J.Level.set(pos, Terrain.WATER)
		Splash.at(pos, 0xFF507B5D, 10)
	elseif terr == Terrain.REGION_DECO_ALT then
		J.Level.set(pos, Terrain.EMPTY_SP)
		Splash.at(pos, 0xFF507B5D, 10)
	end
	RegularLevel.destroy(self, pos)
end

function SewerLevel.addSewerVisuals(level: any, group: any)
	for i = 0, level:length() - 1 do
		if level.map[i] == J.Terrain.WALL_DECO then
			group:add(Class.make(SewerLevel.Sink, i))
		end
	end
end

function SewerLevel:tileName(tile: number): string
	local Terrain = J.Terrain
	if tile == Terrain.WATER then
		return J.Messages.get(SewerLevel, "water_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return J.Messages.get(SewerLevel, "region_deco_name")
	else
		return RegularLevel.tileName(self, tile)
	end
end

function SewerLevel:tileDesc(tile: number): string
	local Terrain = J.Terrain
	if tile == Terrain.EMPTY_DECO then
		return J.Messages.get(SewerLevel, "empty_deco_desc")
	elseif tile == Terrain.BOOKSHELF then
		return J.Messages.get(SewerLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return J.Messages.get(SewerLevel, "region_deco_desc")
	else
		return RegularLevel.tileDesc(self, tile)
	end
end

-- ---------- SewerLevel.Sink (private static, an Emitter) ----------

local Emitter = J.Emitter
local Sink = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel$Sink", Emitter)
SewerLevel.Sink = Sink

local sinkFactory: any = nil
-- the static anonymous Emitter.Factory, made on first use
local function factory(): any
	if sinkFactory == nil then
		sinkFactory = Class.make(Emitter.Factory)
		sinkFactory.emit = function(_self: any, emitter: any, _index: number, x: number, y: number)
			local p = emitter:recycle(SewerLevel.WaterParticle)
			p:reset(x, y)
		end
	end
	return sinkFactory
end

function Sink:init(pos: number)
	Emitter.init(self)

	self.rippleDelay = 0

	self._pos = pos

	local p = J.DungeonTilemap.tileCenterToWorld(pos)
	self:pos(f32(p.x - 2), f32(p.y + 3), 4, 0)

	self:pour(factory(), f32(0.1))
end

function Sink:update()
	local Dungeon = J.Dungeon
	self.visible = self._pos < Dungeon.level.heroFOV.length and Dungeon.level.heroFOV[self._pos]
	if self.visible then
		Emitter.update(self)

		if not self:isFrozen() then
			self.rippleDelay = f32(self.rippleDelay - f32(J.Game.elapsed))
			if self.rippleDelay <= 0 then
				local ripple = J.GameScene.ripple(self._pos + Dungeon.level:width())
				if ripple ~= nil then
					ripple.y = f32(ripple.y - J.DungeonTilemap.SIZE / 2)
					self.rippleDelay = J.Random.Float(f32(0.4), f32(0.6))
				end
			end
		end
	end
end

-- ---------- SewerLevel.WaterParticle (public static final, a PixelParticle) ----------

local PixelParticle = J.PixelParticle
local WaterParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.SewerLevel$WaterParticle", PixelParticle)
SewerLevel.WaterParticle = WaterParticle

function WaterParticle:init()
	PixelParticle.init(self)

	self.acc.y = 50
	self.am = 0.5

	self:color(J.ColorMath.random(0xb6ccc2, 0x3b6653))
	self:size(2)
end

function WaterParticle:reset(x: number, y: number)
	self:revive()

	self.x = f32(x)
	self.y = f32(y)

	self.speed:set(J.Random.Float(-2, 2), 0)

	self.lifespan = f32(0.4)
	self.left = self.lifespan
end

return SewerLevel
