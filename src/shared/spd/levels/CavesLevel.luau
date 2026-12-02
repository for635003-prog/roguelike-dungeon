-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/CavesLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested Vein and Sparkle (CavesLevel.Vein, CavesLevel.Sparkle). Vein's
-- field `visible` is Gizmo's own. The anonymous WndOptions of activateTransition is a WndOptions
-- with its onSelect assigned on the instance (docs/PORTING.md section 3); its call to
-- CavesLevel.super.activateTransition is RegularLevel's.
--
-- Checked against the full dumps of tools/oracle/levelgen (floors 11 to 15) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local f32 = J.Jm.f32

local RegularLevel = J.RegularLevel
local CavesLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.CavesLevel", RegularLevel)

function CavesLevel:init()
	RegularLevel.init(self)
	self.color1 = 0x534f3e
	self.color2 = 0xb9d661
end

function CavesLevel.__clinit()
	local Music = J.Assets.Music
	CavesLevel.CAVES_TRACK_LIST =
		JArray.of(Music.CAVES_1, Music.CAVES_2, Music.CAVES_2, Music.CAVES_1, Music.CAVES_3, Music.CAVES_3)
end
CavesLevel.CAVES_TRACK_CHANCES = JArray.of(1, 1, 0.5, 0.25, 1, 0.5)

function CavesLevel:playLevelMusic()
	local Music = J.Music
	if J.Statistics.amuletObtained then
		Music.INSTANCE:play(J.Assets.Music.CAVES_TENSE, true)
	else
		Music.INSTANCE:playTracks(CavesLevel.CAVES_TRACK_LIST, CavesLevel.CAVES_TRACK_CHANCES, false)
	end
end

function CavesLevel:initRooms(): any
	return J.Blacksmith.Quest.spawn(RegularLevel.initRooms(self))
end

function CavesLevel:standardRooms(forceMax: boolean): number
	if forceMax then
		return 7
	end
	--6 to 7, average 6.333
	return 6 + J.Random.chances(JArray.of(2, 1))
end

function CavesLevel:specialRooms(forceMax: boolean): number
	if forceMax then
		return 3
	end
	--2 to 3, average 2.2
	return 2 + J.Random.chances(JArray.of(4, 1))
end

function CavesLevel:painter(): any
	local Feeling = J.Level.Feeling
	return Class.make(J.CavesPainter)
		:setWater(if self.feeling == Feeling.WATER then f32(0.85) else f32(0.30), 6)
		:setGrass(if self.feeling == Feeling.GRASS then f32(0.65) else f32(0.15), 3)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function CavesLevel:activateTransition(hero: any, transition: any): boolean
	local Blacksmith = J.Blacksmith
	local Quest = Blacksmith.Quest
	if
		transition.type == J.LevelTransition.Type.BRANCH_EXIT
		and (not Quest.given() or Quest.completed() or not Quest.started())
	then
		local smith = nil
		for _, c in J.Actor.chars() do
			if Class.isA(c, Blacksmith) then
				smith = c
				break
			end
		end

		local Messages = J.Messages
		if smith == nil or not Quest.given() or Quest.completed() then
			J.GLog.w(Messages.get(Blacksmith, "entrance_blocked"))
		else
			local pick = hero.belongings:getItem(J.Pickaxe)
			J.Game.runOnRenderThread(function()
				local GameScene = J.GameScene
				if pick == nil then
					GameScene.show(
						Class.make(
							J.WndTitledMessage,
							Class.make(J.BlacksmithSprite),
							Messages.titleCase(Messages.get(Blacksmith, "name")),
							Messages.get(Blacksmith, "lost_pick")
						)
					)
				else
					local wnd = Class.make(
						J.WndOptions,
						Class.make(J.BlacksmithSprite),
						Messages.titleCase(Messages.get(Blacksmith, "name")),
						Messages.get(Blacksmith, "quest_start_prompt"),
						Messages.get(Blacksmith, "enter_yes"),
						Messages.get(Blacksmith, "enter_no")
					)
					wnd.onSelect = function(_wnd: any, index: number)
						if index == 0 then
							Quest.start()
							RegularLevel.activateTransition(self, hero, transition)
						end
					end
					GameScene.show(wnd)
				end
			end)
		end
		return false
	else
		return RegularLevel.activateTransition(self, hero, transition)
	end
end

function CavesLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_CAVES
end

function CavesLevel:waterTex(): string?
	return J.Assets.Environment.WATER_CAVES
end

function CavesLevel:trapClasses(): any
	return JArray.of(
		J.BurningTrap,
		J.PoisonDartTrap,
		J.FrostTrap,
		J.StormTrap,
		J.CorrosionTrap,
		J.GrippingTrap,
		J.RockfallTrap,
		J.GuardianTrap,
		J.ConfusionTrap,
		J.SummoningTrap,
		J.WarpingTrap,
		J.PitfallTrap,
		J.GatewayTrap,
		J.GeyserTrap
	)
end

function CavesLevel:trapChances(): any
	return JArray.of(4, 4, 4, 4, 4, 2, 2, 2, 1, 1, 1, 1, 1, 1)
end

function CavesLevel:tileName(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
	if tile == Terrain.GRASS then
		return Messages.get(CavesLevel, "grass_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CavesLevel, "high_grass_name")
	elseif tile == Terrain.WATER then
		return Messages.get(CavesLevel, "water_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CavesLevel, "region_deco_name")
	else
		return RegularLevel.tileName(self, tile)
	end
end

function CavesLevel:tileDesc(tile: number): string
	local Terrain, Messages = J.Terrain, J.Messages
	if tile == Terrain.ENTRANCE or tile == Terrain.ENTRANCE_SP then
		return Messages.get(CavesLevel, "entrance_desc")
	elseif tile == Terrain.EXIT then
		return Messages.get(CavesLevel, "exit_desc")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(CavesLevel, "high_grass_desc")
	elseif tile == Terrain.WALL_DECO then
		return Messages.get(CavesLevel, "wall_deco_desc")
	elseif tile == Terrain.BOOKSHELF then
		return Messages.get(CavesLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(CavesLevel, "region_deco_desc")
	else
		return RegularLevel.tileDesc(self, tile)
	end
end

function CavesLevel:addVisuals(): any
	RegularLevel.addVisuals(self)
	CavesLevel.addCavesVisuals(self, self.visuals)
	return self.visuals
end

-- addCavesVisuals(Level, Group) and addCavesVisuals(Level, Group, boolean overHang)
function CavesLevel.addCavesVisuals(level: any, group: any, overHang: boolean?)
	for i = 0, level:length() - 1 do
		if level.map[i] == J.Terrain.WALL_DECO then
			group:add(Class.make(CavesLevel.Vein, i, overHang == true))
		end
	end
end

-- ---------- CavesLevel.Vein (private static, a Group) ----------

local Group = J.Group
local Vein = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.CavesLevel$Vein", Group)
CavesLevel.Vein = Vein

-- Vein(int pos) and Vein(int pos, boolean includeOverhang)
function Vein:init(pos: number, includeOverhang: boolean?)
	Group.init(self)

	self.pos = pos
	self.includeOverhang = includeOverhang == true

	self.delay = J.Random.Float(2)
end

function Vein:update()
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Random = J.Random
	local DungeonTilemap = J.DungeonTilemap

	self.visible = self.pos < Dungeon.level.heroFOV.length and Dungeon.level.heroFOV[self.pos]
	if self.visible then
		Group.update(self)

		self.delay = f32(self.delay - f32(J.Game.elapsed))
		if self.delay <= 0 then
			--pickaxe can remove the ore, should remove the sparkling too.
			if Dungeon.level.map[self.pos] ~= Terrain.WALL_DECO then
				self:kill()
				return
			end

			self.delay = Random.Float()

			local p = DungeonTilemap.tileToWorld(self.pos)
			if
				self.includeOverhang
				and not J.DungeonTileSheet.wallStitcheable(Dungeon.level.map[self.pos - Dungeon.level:width()])
			then
				--also sparkles in the bottom 1/2 of the upper tile. Increases particle frequency by 50% accordingly.
				self.delay = f32(self.delay * f32(0.67))
				p.y = f32(p.y - DungeonTilemap.SIZE / 2)
				self:recycle(CavesLevel.Sparkle):reset(
					f32(p.x + Random.Float(DungeonTilemap.SIZE)),
					f32(p.y + Random.Float(f32(DungeonTilemap.SIZE * 1.5)))
				)
			else
				self:recycle(CavesLevel.Sparkle)
					:reset(f32(p.x + Random.Float(DungeonTilemap.SIZE)), f32(p.y + Random.Float(DungeonTilemap.SIZE)))
			end
		end
	end
end

-- ---------- CavesLevel.Sparkle (public static final, a PixelParticle) ----------

local PixelParticle = J.PixelParticle
local Sparkle = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.CavesLevel$Sparkle", PixelParticle)
CavesLevel.Sparkle = Sparkle

function Sparkle:reset(x: number, y: number)
	self:revive()

	self.x = x
	self.y = y

	self.lifespan = f32(0.5)
	self.left = self.lifespan
end

function Sparkle:update()
	PixelParticle.update(self)

	local p = f32(self.left / self.lifespan)
	self.am = if p < 0.5 then f32(p * 2) else f32((1 - p) * 2)
	self:size(f32(self.am * 2))
end

return CavesLevel
