-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/SewerBossLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class.
--
-- Checked against the full dumps of tools/oracle/levelgen by tests/spec/levelgen.spec.luau, against
-- its rooms mode by tests/spec/rooms.spec.luau, and randomRespawnCell against
-- tools/oracle/ConsumablesOracle.java by tests/spec/consumables.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local f32 = J.Jm.f32

local SewerLevel = J.SewerLevel
local SewerBossLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.SewerBossLevel", SewerLevel)

function SewerBossLevel:init()
	SewerLevel.init(self)
	self.color1 = 0x48763c
	self.color2 = 0x59994a
end

function SewerBossLevel:playLevelMusic()
	local Music = J.Music
	local Assets = J.Assets
	if self.locked then
		Music.INSTANCE:play(Assets.Music.SEWERS_BOSS, true)
		return
	end

	local gooAlive = false
	for _, m in self.mobs do
		if Class.isA(m, J.Goo) then
			gooAlive = true
			break
		end
	end

	if gooAlive then
		Music.INSTANCE:end_()
	else
		Music.INSTANCE:playTracks(J.SewerLevel.SEWER_TRACK_LIST, J.SewerLevel.SEWER_TRACK_CHANCES, false)
	end
end

function SewerBossLevel:initRooms(): any
	local initRooms = Class.make(J.ArrayList)

	self.roomEntrance = Class.make(J.SewerBossEntranceRoom)
	initRooms:add(self.roomEntrance)
	self.roomExit = Class.make(J.SewerBossExitRoom)
	initRooms:add(self.roomExit)

	local standards = self:standardRooms(true)
	for _ = 0, standards - 1 do
		local s = J.StandardRoom.createRoom()
		--force to normal size
		s:setSizeCat(0, 0)
		initRooms:add(s)
	end

	local gooRoom = J.GooBossRoom.randomGooRoom()
	initRooms:add(gooRoom)
	self._builder:setLandmarkRoom(gooRoom)
	initRooms:add(Class.make(J.RatKingRoom))
	return initRooms
end

function SewerBossLevel:standardRooms(forceMax: boolean): number
	if forceMax then
		return 3
	end
	--2 to 3, average 2.5
	return 2 + J.Random.chances(JArray.of(1, 1))
end

function SewerBossLevel:builder(): any
	return Class.make(J.FigureEightBuilder)
		:setLoopShape(2, J.Random.Float(f32(0.3), f32(0.8)), 0)
		:setPathLength(1, JArray.of(1))
		:setTunnelLength(JArray.of(1, 2), JArray.of(1))
end

function SewerBossLevel:painter(): any
	return Class.make(J.SewerPainter)
		:setWater(f32(0.50), 5)
		:setGrass(f32(0.20), 4)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function SewerBossLevel:nTraps(): number
	return 0
end

function SewerBossLevel:createMobs() end

function SewerBossLevel:addRespawner(): any
	return nil
end

function SewerBossLevel:createItems()
	local Random = J.Random
	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		local pos
		repeat
			pos = self:pointToCell(self.roomEntrance:random())
		until not (pos == self:entrance() or self.solid[pos])
		for _, i in bonesItems do
			self:drop(i, pos):setHauntedIfCursed().type = J.Heap.Type.REMAINS
		end
	end
	Random.popGenerator()
end

function SewerBossLevel:randomRespawnCell(ch: any): number
	local Actor = J.Actor
	local Char = J.Char
	local candidates = Class.make(J.ArrayList)
	for _, p in self.roomEntrance:getPoints() do
		local cell = self:pointToCell(p)
		if
			self.passable[cell]
			and self.roomEntrance:inside(p)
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

function SewerBossLevel:seal()
	if not self.locked then
		SewerLevel.seal(self)

		J.Statistics.qualifiedForBossChallengeBadge = true

		local Terrain = J.Terrain
		local GameScene = J.GameScene
		J.Level.set(self:entrance(), Terrain.WATER)
		GameScene.updateMap(self:entrance())
		GameScene.ripple(self:entrance())

		J.Game.runOnRenderThread(function()
			J.Music.INSTANCE:play(J.Assets.Music.SEWERS_BOSS, true)
		end)
	end
end

function SewerBossLevel:unseal()
	if self.locked then
		SewerLevel.unseal(self)

		J.Level.set(self:entrance(), J.Terrain.ENTRANCE)
		J.GameScene.updateMap(self:entrance())

		J.Game.runOnRenderThread(function()
			local Music = J.Music
			Music.INSTANCE:fadeOut(5, function()
				Music.INSTANCE:end_()
			end)
		end)
	end
end

function SewerBossLevel:addVisuals(): any
	SewerLevel.addVisuals(self)
	local Terrain = J.Terrain
	if self.map[self:exit() - 1] ~= Terrain.WALL_DECO then
		self.visuals:add(Class.make(J.PrisonLevel.Torch, self:exit() - 1))
	end
	if self.map[self:exit() + 1] ~= Terrain.WALL_DECO then
		self.visuals:add(Class.make(J.PrisonLevel.Torch, self:exit() + 1))
	end
	return self.visuals
end

function SewerBossLevel:restoreFromBundle(bundle: any)
	SewerLevel.restoreFromBundle(self, bundle)
	self.roomExit = self.roomEntrance
end

return SewerBossLevel
