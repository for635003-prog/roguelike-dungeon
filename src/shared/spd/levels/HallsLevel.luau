-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/HallsLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Stream and FireParticle (HallsLevel.Stream,
-- HallsLevel.FireParticle). Stream's field `pos` is `_pos` (Group has no such method, but Gizmo's
-- subclasses do; kept apart as PrisonLevel.Torch keeps it); PixelParticle's field `size` is `_size`
-- (the field rule).
--
-- Checked against the full dumps of tools/oracle/levelgen (floors 21 to 24) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local f32 = J.Jm.f32

local RegularLevel = J.RegularLevel
local HallsLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.HallsLevel", RegularLevel)

function HallsLevel:init()
	RegularLevel.init(self)
	self.viewDistance = math.min(26 - J.Dungeon.depth, self.viewDistance)

	self.color1 = 0x801500
	self.color2 = 0xa68521
end

function HallsLevel.__clinit()
	local Music = J.Assets.Music
	HallsLevel.HALLS_TRACK_LIST =
		JArray.of(Music.HALLS_1, Music.HALLS_2, Music.HALLS_2, Music.HALLS_1, Music.HALLS_3, Music.HALLS_3)
end
HallsLevel.HALLS_TRACK_CHANCES = JArray.of(1, 1, 0.5, 0.25, 1, 0.5)

function HallsLevel:playLevelMusic()
	local Music = J.Music
	if J.Statistics.amuletObtained then
		Music.INSTANCE:play(J.Assets.Music.HALLS_TENSE, true)
	else
		Music.INSTANCE:playTracks(HallsLevel.HALLS_TRACK_LIST, HallsLevel.HALLS_TRACK_CHANCES, false)
	end
end

function HallsLevel:initRooms(): any
	local rooms = RegularLevel.initRooms(self)

	rooms:add(Class.make(J.DemonSpawnerRoom))

	return rooms
end

function HallsLevel:standardRooms(forceMax: boolean): number
	if forceMax then
		return 9
	end
	--8 to 9, average 8.33
	return 8 + J.Random.chances(JArray.of(2, 1))
end

function HallsLevel:specialRooms(forceMax: boolean): number
	if forceMax then
		return 3
	end
	--2 to 3, average 2.5
	return 2 + J.Random.chances(JArray.of(1, 1))
end

function HallsLevel:painter(): any
	local Feeling = J.Level.Feeling
	return Class.make(J.HallsPainter)
		:setWater(if self.feeling == Feeling.WATER then f32(0.70) else f32(0.15), 6)
		:setGrass(if self.feeling == Feeling.GRASS then f32(0.65) else f32(0.10), 3)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function HallsLevel:create()
	self:addItemToSpawn(Class.make(J.Torch))
	self:addItemToSpawn(Class.make(J.Torch))
	RegularLevel.create(self)
end

function HallsLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_HALLS
end

function HallsLevel:waterTex(): string?
	return J.Assets.Environment.WATER_HALLS
end

function HallsLevel:trapClasses(): any
	return JArray.of(
		J.FrostTrap,
		J.StormTrap,
		J.CorrosionTrap,
		J.BlazingTrap,
		J.DisintegrationTrap,
		J.RockfallTrap,
		J.FlashingTrap,
		J.GuardianTrap,
		J.WeakeningTrap,
		J.DisarmingTrap,
		J.SummoningTrap,
		J.WarpingTrap,
		J.CursingTrap,
		J.GrimTrap,
		J.PitfallTrap,
		J.DistortionTrap,
		J.GatewayTrap,
		J.GeyserTrap
	)
end

function HallsLevel:trapChances(): any
	return JArray.of(4, 4, 4, 4, 4, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1)
end

function HallsLevel:tileName(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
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
		return RegularLevel.tileName(self, tile)
	end
end

function HallsLevel:tileDesc(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
	if tile == Terrain.WATER then
		return Messages.get(HallsLevel, "water_desc")
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return Messages.get(HallsLevel, "statue_desc")
	elseif tile == Terrain.BOOKSHELF then
		return Messages.get(HallsLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(HallsLevel, "region_deco_desc")
	else
		return RegularLevel.tileDesc(self, tile)
	end
end

function HallsLevel:addVisuals(): any
	RegularLevel.addVisuals(self)
	HallsLevel.addHallsVisuals(self, self.visuals)
	return self.visuals
end

function HallsLevel.addHallsVisuals(level: any, group: any)
	for i = 0, level:length() - 1 do
		if level.map[i] == J.Terrain.WATER then
			group:add(Class.make(HallsLevel.Stream, i))
		end
	end
end

-- ---------- HallsLevel.Stream (private static, a Group) ----------

local Group = J.Group
local Stream = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.HallsLevel$Stream", Group)
HallsLevel.Stream = Stream

function Stream:init(pos: number)
	Group.init(self)

	self._pos = pos

	self.delay = J.Random.Float(2)
end

function Stream:update()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local DungeonTilemap = J.DungeonTilemap

	if not Dungeon.level.water[self._pos] then
		self:killAndErase()
		return
	end

	self.visible = self._pos < Dungeon.level.heroFOV.length and Dungeon.level.heroFOV[self._pos]
	if self.visible then
		Group.update(self)

		self.delay = f32(self.delay - f32(J.Game.elapsed))
		if self.delay <= 0 then
			self.delay = Random.Float(2)

			local p = DungeonTilemap.tileToWorld(self._pos)
			self:recycle(HallsLevel.FireParticle)
				:reset(f32(p.x + Random.Float(DungeonTilemap.SIZE)), f32(p.y + Random.Float(DungeonTilemap.SIZE)))
		end
	end
end

function Stream:draw()
	local Blending = J.Blending
	Blending.setLightMode()
	Group.draw(self)
	Blending.setNormalMode()
end

-- ---------- HallsLevel.FireParticle (public static, a PixelParticle.Shrinking) ----------

local Shrinking = J.PixelParticle.Shrinking
local FireParticle = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.HallsLevel$FireParticle", Shrinking)
HallsLevel.FireParticle = FireParticle

function FireParticle:init()
	Shrinking.init(self)

	self:color(0xEE7722)
	self.lifespan = 1

	self.acc:set(0, 80)
end

function FireParticle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.left = self.lifespan

	self.speed:set(0, -40)
	self._size = 4
end

function FireParticle:update()
	Shrinking.update(self)
	local p = f32(self.left / self.lifespan)
	self.am = if p > f32(0.8) then f32((1 - p) * 5) else 1
end

return HallsLevel
