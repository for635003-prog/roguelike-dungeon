-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/treasure/VaultTreasureRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private field `entrance` shares its name with the method entrance() and is
-- `_entrance` (docs/PORTING.md section 3). Random.shuffle(List) is Random.shuffleList. Checked
-- against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local VaultRoom = J.VaultRoom
local VaultTreasureRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.treasure.VaultTreasureRoom", VaultRoom)

function VaultTreasureRoom:init()
	VaultRoom.init(self)
	self._entrance = nil :: any
end

function VaultTreasureRoom:maxConnections(_direction: number): number
	return 1
end

function VaultTreasureRoom:entrance(): any
	if self._entrance == nil then
		if self.connected:isEmpty() then
			return nil
		else
			self._entrance = self.connected:values():get(0)
		end
	end
	return self._entrance
end

local ENTRANCE = "entrance"

function VaultTreasureRoom:storeInBundle(bundle: any)
	VaultRoom.storeInBundle(self, bundle)
	if self:entrance() ~= nil then
		bundle:put(ENTRANCE, self:entrance())
	end
end

function VaultTreasureRoom:restoreFromBundle(bundle: any)
	VaultRoom.restoreFromBundle(self, bundle)
	if bundle:contains(ENTRANCE) then
		self._entrance = bundle:get(ENTRANCE)
	end
end

function VaultTreasureRoom:canPlaceItem(_p: any, _l: any): boolean
	return false
end

function VaultTreasureRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false
end

function VaultTreasureRoom.__clinit()
	local Arrays = J.Arrays
	VaultTreasureRoom.T1_ROOMS = Class.make(
		J.ArrayList,
		Arrays.asList(J.VaultFlamePathRoom, J.VaultLaserTreasureRoom, J.VaultCircleScanTreasureRoom)
	)

	VaultTreasureRoom.T2_ROOMS = Class.make(
		J.ArrayList,
		Arrays.asList(J.VaultSingleEnemyTreasureRoom, J.VaultBookcaseTreasureRoom, J.VaultFlamesTreasureRoom)
	)

	VaultTreasureRoom.T3_ROOMS = Class.make(
		J.ArrayList,
		Arrays.asList(J.VaultManyScansRoom, J.VaultMultipleEnemyTreasureRoom, J.VaultHardLaserTreasureRoom)
	)

	VaultTreasureRoom.treasuresToSpawn = Class.make(J.ArrayList)
end

--no need to persist this over time like specials, so we just generate once
function VaultTreasureRoom.generateRoomList()
	local Random, ArrayList = J.Random, J.ArrayList
	local T1s = Class.make(ArrayList, VaultTreasureRoom.T1_ROOMS)
	Random.shuffleList(T1s)
	local T2s = Class.make(ArrayList, VaultTreasureRoom.T2_ROOMS)
	Random.shuffleList(T2s)
	local T3s = Class.make(ArrayList, VaultTreasureRoom.T3_ROOMS)
	Random.shuffleList(T3s)

	local fullList = Class.make(ArrayList)
	--always generate in order of T1, T2, T3
	fullList:add(T1s)
	fullList:add(T2s)
	fullList:add(T3s)

	VaultTreasureRoom.treasuresToSpawn = Class.make(ArrayList)
	while not fullList:isEmpty() do
		local current = fullList:removeAt(0)
		VaultTreasureRoom.treasuresToSpawn:add(current:removeAt(0))
		if not current:isEmpty() then
			fullList:add(current)
		end
	end
end

function VaultTreasureRoom.nextRoom(): any
	return J.Reflection.newInstance(VaultTreasureRoom.treasuresToSpawn:removeAt(0))
end

return VaultTreasureRoom
