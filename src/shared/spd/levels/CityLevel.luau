-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/CityLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested GreenFlame, GreenFlameParticle, Smoke and SmokeParticle
-- (CityLevel.GreenFlame and so on; CityLevel.SmokeParticle is not effects.particles.SmokeParticle).
-- The emitters' field `pos` (the cell) is `_pos`: Emitter has a method pos() (docs/PORTING.md
-- section 3). The anonymous WndOptions of the Imp's vault is a WndOptions with its onSelect
-- assigned; its call to CityLevel.super.activateTransition is RegularLevel's.
--
-- Checked against the full dumps of tools/oracle/levelgen (floors 16 to 20) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local f32 = J.Jm.f32

local RegularLevel = J.RegularLevel
local CityLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.CityLevel", RegularLevel)

function CityLevel:init()
	RegularLevel.init(self)
	self.color1 = 0x4b6636
	self.color2 = 0xf2f2f2
end

-- an anonymous Emitter.Factory: an instance with emit (and lightMode) set (docs/PORTING.md section 3)
local function factory(particle: () -> any, light: boolean): any
	local f = Class.make(J.Emitter.Factory)
	f.emit = function(_self: any, emitter: any, _index: number, x: number, y: number)
		local p = emitter:recycle(particle())
		p:reset(x, y)
	end
	if light then
		f.lightMode = function(): boolean
			return true
		end
	end
	return f
end

function CityLevel.__clinit()
	local Music = J.Assets.Music
	CityLevel.CITY_TRACK_LIST =
		JArray.of(Music.CITY_1, Music.CITY_2, Music.CITY_2, Music.CITY_1, Music.CITY_3, Music.CITY_3)

	-- the nested emitters' public static final factories
	CityLevel.GreenFlame.factory = factory(function()
		return CityLevel.GreenFlameParticle
	end, true)
	CityLevel.Smoke.factory = factory(function()
		return CityLevel.SmokeParticle
	end, false)
end
CityLevel.CITY_TRACK_CHANCES = JArray.of(1, 1, 0.5, 0.25, 1, 0.5)

function CityLevel:playLevelMusic()
	local Music = J.Music
	if J.Statistics.amuletObtained then
		Music.INSTANCE:play(J.Assets.Music.CITY_TENSE, true)
	else
		Music.INSTANCE:playTracks(CityLevel.CITY_TRACK_LIST, CityLevel.CITY_TRACK_CHANCES, false)
	end
end

function CityLevel:standardRooms(forceMax: boolean): number
	if forceMax then
		return 8
	end
	--6 to 8, average 7
	return 6 + J.Random.chances(JArray.of(1, 3, 1))
end

function CityLevel:specialRooms(forceMax: boolean): number
	if forceMax then
		return 3
	end
	--2 to 3, average 2.33
	return 2 + J.Random.chances(JArray.of(2, 1))
end

function CityLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_CITY
end

function CityLevel:waterTex(): string?
	return J.Assets.Environment.WATER_CITY
end

function CityLevel:painter(): any
	local Feeling = J.Level.Feeling
	return Class.make(J.CityPainter)
		:setWater(if self.feeling == Feeling.WATER then f32(0.90) else f32(0.30), 4)
		:setGrass(if self.feeling == Feeling.GRASS then f32(0.80) else f32(0.20), 3)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function CityLevel:trapClasses(): any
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
		J.PitfallTrap,
		J.DistortionTrap,
		J.GatewayTrap,
		J.GeyserTrap
	)
end

function CityLevel:trapChances(): any
	return JArray.of(4, 4, 4, 4, 4, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1)
end

function CityLevel:activateTransition(hero: any, transition: any): boolean
	if transition.type == J.LevelTransition.Type.BRANCH_EXIT then
		local Imp = J.Imp
		if
			Imp.Quest.isOld()
			or Imp.Quest.isCompleted()
			or not Imp.Quest.given()
			or hero:buff(J.AscensionChallenge) ~= nil
			or hero:buff(J.LostInventory) ~= nil
		then
			return false
		end

		J.Game.runOnRenderThread(function()
			local Messages = J.Messages
			local WndOptions = J.WndOptions
			local wnd = Class.make(
				WndOptions,
				Class.make(J.ImpSprite),
				Messages.titleCase(Messages.get(Imp, "name")),
				Messages.get(Imp, "enter_text"),
				Messages.get(Imp, "enter_yes"),
				Messages.get(Imp, "enter_no")
			)
			wnd.onSelect = function(_this: any, index: number)
				if index == 0 then
					local Dungeon = J.Dungeon
					Dungeon.hero:live() --clears all non-persist buffs, resets hunger/regen
					hero.HP = hero.HT --full heal

					local EscapeCrystal = J.EscapeCrystal
					local crystal = hero.belongings:getItem(EscapeCrystal)
					if crystal == nil then
						crystal = Class.make(EscapeCrystal)
					else
						crystal:detachAll(Dungeon.hero.belongings.backpack)
					end
					if crystal.storedItems == nil then
						crystal:storeHeroBelongings(Dungeon.hero)
					end
					crystal:collect()
					hero.belongings._armor = Class.make(J.ClothArmor)
					hero.belongings._armor:identify()
					hero:updateHT(false)
					RegularLevel.activateTransition(self, hero, transition)
				end
			end
			J.GameScene.show(wnd)
		end)
		return false
	else
		return RegularLevel.activateTransition(self, hero, transition)
	end
end

function CityLevel:initRooms(): any
	return J.Imp.Quest.spawn(RegularLevel.initRooms(self))
end

function CityLevel:tileName(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
	if tile == Terrain.WATER then
		return Messages.get(CityLevel, "water_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CityLevel, "high_grass_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CityLevel, "region_deco_name")
	else
		return RegularLevel.tileName(self, tile)
	end
end

function CityLevel:tileDesc(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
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
		return RegularLevel.tileDesc(self, tile)
	end
end

function CityLevel:addVisuals(): any
	RegularLevel.addVisuals(self)
	CityLevel.addCityVisuals(self, self.visuals)
	return self.visuals
end

function CityLevel.addCityVisuals(level: any, group: any)
	for i = 0, level:length() - 1 do
		if level.map[i] == J.Terrain.WALL_DECO then
			group:add(Class.make(CityLevel.Smoke, i))
		end
	end
end

function CityLevel:addWallVisuals(): any
	RegularLevel.addWallVisuals(self)
	CityLevel.addCityWallVisuals(self, self.wallVisuals)
	return self.wallVisuals
end

function CityLevel.addCityWallVisuals(level: any, group: any)
	local Terrain = J.Terrain
	for i = 0, level:length() - 1 do
		if level.map[i] == Terrain.REGION_DECO or level.map[i] == Terrain.REGION_DECO_ALT then
			group:add(Class.make(CityLevel.GreenFlame, i))
		end
	end
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.CityLevel$"

-- ---------- CityLevel.GreenFlame (public static, an Emitter) ----------

local Emitter = J.Emitter
local GreenFlame = Class.new(PREFIX .. "GreenFlame", Emitter)
CityLevel.GreenFlame = GreenFlame

function GreenFlame:init(pos: number)
	Emitter.init(self)

	self._pos = pos

	local p = J.DungeonTilemap.raisedTileCenterToWorld(pos)
	self:pos(f32(p.x - 2), f32(p.y - 5), 4, 4)

	self:pour(GreenFlame.factory, f32(0.1))
end

function GreenFlame:update()
	local Dungeon = J.Dungeon
	self.visible = self._pos < Dungeon.level.heroFOV.length and Dungeon.level.heroFOV[self._pos]
	if self.visible then
		Emitter.update(self)
	end
end

-- ---------- CityLevel.GreenFlameParticle (public static, an ElmoParticle) ----------

local ElmoParticle = J.ElmoParticle
local GreenFlameParticle = Class.new(PREFIX .. "GreenFlameParticle", ElmoParticle)
CityLevel.GreenFlameParticle = GreenFlameParticle

function GreenFlameParticle:init()
	ElmoParticle.init(self)
	self.acc:set(0, -40)
end

-- ---------- CityLevel.Smoke (public static, an Emitter) ----------

local Smoke = Class.new(PREFIX .. "Smoke", Emitter)
CityLevel.Smoke = Smoke

function Smoke:init(pos: number)
	Emitter.init(self)

	self._pos = pos

	local p = J.DungeonTilemap.tileCenterToWorld(pos)
	self:pos(f32(p.x - 6), f32(p.y - 4), 12, 12)

	self:pour(Smoke.factory, f32(0.2))
end

function Smoke:update()
	local Dungeon = J.Dungeon
	self.visible = self._pos < Dungeon.level.heroFOV.length and Dungeon.level.heroFOV[self._pos]
	if self.visible then
		Emitter.update(self)
	end
end

-- ---------- CityLevel.SmokeParticle (public static final, a PixelParticle) ----------

local PixelParticle = J.PixelParticle
local SmokeParticle = Class.new(PREFIX .. "SmokeParticle", PixelParticle)
CityLevel.SmokeParticle = SmokeParticle

function SmokeParticle:init()
	PixelParticle.init(self)

	self:color(0x000000)
	local Random = J.Random
	local sx = Random.Float(-2, 4)
	self.speed:set(sx, -Random.Float(3, 6))
end

function SmokeParticle:reset(x: number, y: number)
	self:revive()

	self.x = f32(x)
	self.y = f32(y)

	self.lifespan = 2
	self.left = self.lifespan
end

function SmokeParticle:update()
	PixelParticle.update(self)
	local p = f32(self.left / self.lifespan)
	self.am = if p > f32(0.8) then f32(1 - p) else f32(p * f32(0.25))
	self:size(f32(6 - f32(p * 3)))
end

return CityLevel
