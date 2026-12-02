-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/PrisonLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Torch (PrisonLevel.Torch). Torch's field `pos` (the cell) is
-- `_pos`: Emitter has a method pos() (docs/PORTING.md section 3). The private Boolean
-- wandmakerQuestWasActive keeps Java's three states: nil, true, false.
--
-- Checked against the full dumps of tools/oracle/levelgen by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local f32 = J.Jm.f32

local RegularLevel = J.RegularLevel
local PrisonLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.PrisonLevel", RegularLevel)

function PrisonLevel:init()
	RegularLevel.init(self)
	self.color1 = 0x6a723d
	self.color2 = 0x88924c

	self.wandmakerQuestWasActive = nil
end

function PrisonLevel.__clinit()
	local Music = J.Assets.Music
	PrisonLevel.PRISON_TRACK_LIST =
		JArray.of(Music.PRISON_1, Music.PRISON_2, Music.PRISON_2, Music.PRISON_1, Music.PRISON_3, Music.PRISON_3)
end
PrisonLevel.PRISON_TRACK_CHANCES = JArray.of(1, 1, 0.5, 0.25, 1, 0.5)

function PrisonLevel:playLevelMusic()
	local Music = J.Music
	local Wandmaker = J.Wandmaker
	if Wandmaker.Quest.active() or J.Statistics.amuletObtained then
		Music.INSTANCE:play(J.Assets.Music.PRISON_TENSE, true)
	else
		Music.INSTANCE:playTracks(PrisonLevel.PRISON_TRACK_LIST, PrisonLevel.PRISON_TRACK_CHANCES, false)
	end
	self.wandmakerQuestWasActive = Wandmaker.Quest.active()
end

function PrisonLevel:initRooms(): any
	return J.Wandmaker.Quest.spawnRoom(RegularLevel.initRooms(self))
end

function PrisonLevel:createMobs()
	J.Wandmaker.Quest.spawnWandmaker(self, self.roomEntrance)
	RegularLevel.createMobs(self)
end

function PrisonLevel:standardRooms(forceMax: boolean): number
	if forceMax then
		return 6
	end
	--5 to 6, average 5.5
	return 5 + J.Random.chances(JArray.of(1, 1))
end

function PrisonLevel:specialRooms(forceMax: boolean): number
	if forceMax then
		return 3
	end
	--1 to 3, average 2.0
	return 1 + J.Random.chances(JArray.of(1, 3, 1))
end

function PrisonLevel:painter(): any
	local Feeling = J.Level.Feeling
	return Class.make(J.PrisonPainter)
		:setWater(if self.feeling == Feeling.WATER then f32(0.90) else f32(0.30), 4)
		:setGrass(if self.feeling == Feeling.GRASS then f32(0.80) else f32(0.20), 3)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function PrisonLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_PRISON
end

function PrisonLevel:waterTex(): string?
	return J.Assets.Environment.WATER_PRISON
end

function PrisonLevel:trapClasses(): any
	return JArray.of(
		J.ChillingTrap,
		J.ShockingTrap,
		J.ToxicTrap,
		J.BurningTrap,
		J.PoisonDartTrap,
		J.AlarmTrap,
		J.OozeTrap,
		J.GrippingTrap,
		J.ConfusionTrap,
		J.FlockTrap,
		J.SummoningTrap,
		J.TeleportationTrap,
		J.GatewayTrap,
		J.GeyserTrap
	)
end

function PrisonLevel:trapChances(): any
	return JArray.of(4, 4, 4, 4, 4, 2, 2, 2, 1, 1, 1, 1, 1, 1)
end

function PrisonLevel:occupyCell(ch: any)
	RegularLevel.occupyCell(self, ch)
	if ch == J.Dungeon.hero then
		self:updateWandmakerQuestMusic()
	end
end

function PrisonLevel:updateWandmakerQuestMusic()
	local Wandmaker = J.Wandmaker
	if self.wandmakerQuestWasActive == nil then
		self.wandmakerQuestWasActive = Wandmaker.Quest.active()
		return
	end
	if Wandmaker.Quest.active() ~= self.wandmakerQuestWasActive then
		self.wandmakerQuestWasActive = Wandmaker.Quest.active()

		J.Game.runOnRenderThread(function()
			J.Music.INSTANCE:fadeOut(1, function()
				local Dungeon = J.Dungeon
				if Dungeon.level ~= nil then
					Dungeon.level:playLevelMusic()
				end
			end)
		end)
	end
end

function PrisonLevel:tileName(tile: number): string
	local Terrain = J.Terrain
	if tile == Terrain.WATER then
		return J.Messages.get(PrisonLevel, "water_name")
	elseif tile == Terrain.REGION_DECO then
		return J.Messages.get(PrisonLevel, "region_deco_name")
	elseif tile == Terrain.REGION_DECO_ALT then
		return J.Messages.get(PrisonLevel, "region_deco_alt_name")
	else
		return RegularLevel.tileName(self, tile)
	end
end

function PrisonLevel:tileDesc(tile: number): string
	local Terrain = J.Terrain
	if tile == Terrain.EMPTY_DECO then
		return J.Messages.get(PrisonLevel, "empty_deco_desc")
	elseif tile == Terrain.BOOKSHELF then
		return J.Messages.get(PrisonLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO then
		return J.Messages.get(PrisonLevel, "region_deco_desc")
	elseif tile == Terrain.REGION_DECO_ALT then
		return J.Messages.get(PrisonLevel, "region_deco_alt_desc")
	else
		return RegularLevel.tileDesc(self, tile)
	end
end

function PrisonLevel:addVisuals(): any
	RegularLevel.addVisuals(self)
	PrisonLevel.addPrisonVisuals(self, self.visuals)
	return self.visuals
end

function PrisonLevel.addPrisonVisuals(level: any, group: any)
	local Terrain = J.Terrain
	for i = 0, level:length() - 1 do
		if level.map[i] == Terrain.WALL_DECO then
			group:add(Class.make(PrisonLevel.Torch, i))
		end
		--alt deco is a chasm visual in the prison
		if level.map[i] == Terrain.REGION_DECO_ALT then
			group:add(Class.make(J.WindParticle.Wind, i))
		end
	end
end

-- ---------- PrisonLevel.Torch (public static, an Emitter) ----------

local Emitter = J.Emitter
local Torch = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.PrisonLevel$Torch", Emitter)
PrisonLevel.Torch = Torch

function Torch:init(pos: number)
	Emitter.init(self)

	self._pos = pos

	local p = J.DungeonTilemap.tileCenterToWorld(pos)
	self:pos(f32(p.x - 1), f32(p.y + 2), 2, 0)

	self:pour(J.FlameParticle.FACTORY, f32(0.15))

	self:add(Class.make(J.Halo, 12, 0xFFFFCC, f32(0.4)):point(p.x, f32(p.y + 1)))
end

function Torch:update()
	local Dungeon = J.Dungeon
	self.visible = self._pos < Dungeon.level.heroFOV.length and Dungeon.level.heroFOV[self._pos]
	if self.visible then
		Emitter.update(self)
	end
end

return PrisonLevel
