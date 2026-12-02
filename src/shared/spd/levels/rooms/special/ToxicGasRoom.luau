-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/ToxicGasRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested ToxicGasSeed (a Blob) and ToxicVent (a Trap) are fields of the class. Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local ToxicGasRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.ToxicGasRoom", SpecialRoom)

function ToxicGasRoom:minWidth(): number
	return 7
end

function ToxicGasRoom:minHeight(): number
	return 7
end

function ToxicGasRoom:paint(level: any)
	local Painter, Terrain, Blob = J.Painter, J.Terrain, J.Blob

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	Painter.set(level, self:center(), Terrain.STATUE)

	for _, p in self:getPoints() do
		local cell = level:pointToCell(p)
		if level.map[cell] == Terrain.EMPTY then
			--as if gas has been spreading in the room for a while
			Blob.seed(cell, 30, J.ToxicGas, level)
		end
	end

	local traps = math.min(self:width() - 2, self:height() - 2)

	for _ = 0, traps - 1 do
		local cell
		repeat
			cell = level:pointToCell(self:random(2))
		until level.map[cell] == Terrain.EMPTY
		level:setTrap(Class.make(ToxicGasRoom.ToxicVent):reveal(), cell)
		Blob.seed(cell, 12, ToxicGasRoom.ToxicGasSeed, level)
		Painter.set(level, cell, Terrain.INACTIVE_TRAP)
	end

	--skeleton with 2x gold, somewhat far from entry
	--then 2 chests with regular gold (no mimics, chance for trinket catalyst)
	--we generate excess positions to ensure skull is far from entrance
	local goldPositions = Class.make(J.ArrayList)
	for _ = 0, 7 do
		local posToAdd
		repeat
			posToAdd = level:pointToCell(self:random(2))
		until not (level.map[posToAdd] == Terrain.STATUE or goldPositions:contains(posToAdd))
		goldPositions:add(posToAdd)
	end

	local furthestPos = -1
	local entryPos = level:pointToCell(self:entrance())
	for _, i in goldPositions do
		if furthestPos == -1 or level:trueDistance(entryPos, i) > level:trueDistance(entryPos, furthestPos) then
			furthestPos = i
		end
	end

	-- goldPositions.remove((Integer) furthestPos): by value
	goldPositions:remove(furthestPos)
	local mainGold = Class.make(J.Gold):random()
	mainGold:quantity(mainGold:quantity() * 2)
	level:drop(mainGold, furthestPos).type = J.Heap.Type.SKELETON

	for _ = 0, 1 do
		local item = level:findPrizeItem(J.TrinketCatalyst)
		if item == nil then
			item = Class.make(J.Gold):random()
		end
		level:drop(item, goldPositions:removeAt(0)).type = J.Heap.Type.CHEST
	end

	level:addItemToSpawn(Class.make(J.PotionOfPurity))

	self:entrance():set(J.Room.Door.Type.REGULAR)
end

function ToxicGasRoom:canPlaceCharacter(p: any, l: any): boolean
	if not SpecialRoom.canPlaceCharacter(self, p, l) then
		return false
	end
	local gas = l.blobs:get(J.ToxicGas)
	return gas == nil or gas.volume == 0 or gas.cur[l:pointToCell(p)] == 0
end

function ToxicGasRoom:canPlaceTrap(_p: any): boolean
	return false --room is already filled with trap-hazards, no need to add more
end

-- ---------- ToxicGasRoom.ToxicGasSeed ----------

local Blob = J.Blob
local ToxicGasSeed =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.ToxicGasRoom$ToxicGasSeed", Blob)
ToxicGasRoom.ToxicGasSeed = ToxicGasSeed

function ToxicGasSeed:evolve()
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local level = Dungeon.level
	local cell
	local gas = level.blobs:get(J.ToxicGas)
	local area, cur, off = self.area, self.cur, self.off
	local i = area.top - 1
	while i <= area.bottom do
		local j = area.left - 1
		while j <= area.right do
			cell = j + i * level:width()
			if level:insideMap(cell) then
				if level.map[cell] ~= Terrain.INACTIVE_TRAP then
					off[cell] = 0
					j += 1
					continue
				end

				off[cell] = cur[cell]
				self.volume += off[cell]

				-- selene: allow(if_same_then_else)
				if gas == nil or gas.volume == 0 then
					J.GameScene.add(Blob.seed(cell, off[cell], J.ToxicGas))
				elseif gas.cur[cell] <= 9 * off[cell] then
					J.GameScene.add(Blob.seed(cell, off[cell], J.ToxicGas))
				end
			end
			j += 1
		end
		i += 1
	end
end

-- ---------- ToxicGasRoom.ToxicVent ----------

local Trap = J.Trap
local ToxicVent =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.ToxicGasRoom$ToxicVent", Trap)
ToxicGasRoom.ToxicVent = ToxicVent

function ToxicVent:init()
	Trap.init(self)
	self.color = Trap.BLACK
	self.shape = Trap.GRILL

	self.canBeHidden = false
	self.active = false
end

function ToxicVent:desc(): string
	return J.Messages.get(self, "desc")
end

function ToxicVent:activate()
	--does nothing, this trap is just decoration and is always deactivated
end

return ToxicGasRoom
