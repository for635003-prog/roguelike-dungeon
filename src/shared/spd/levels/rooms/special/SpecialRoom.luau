-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/SpecialRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private field `entrance` shares its name with the method entrance(), so the field is
-- `_entrance` (docs/PORTING.md section 3). The public statics runSpecials, floorSpecials and
-- CRYSTAL_KEY_SPECIALS are fields of the class; the private ones are locals here. Checked against
-- the compiled original by tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Room = J.Room
local SpecialRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SpecialRoom", Room)

function SpecialRoom:init()
	Room.init(self)
	self._entrance = nil :: any
end

function SpecialRoom:minWidth(): number
	return 5
end
function SpecialRoom:maxWidth(): number
	return 10
end

function SpecialRoom:minHeight(): number
	return 5
end
function SpecialRoom:maxHeight(): number
	return 10
end

function SpecialRoom:maxConnections(_direction: number): number
	return 1
end

function SpecialRoom:entrance(): any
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

function SpecialRoom:storeInBundle(bundle: any)
	Room.storeInBundle(self, bundle)
	if self:entrance() ~= nil then
		bundle:put(ENTRANCE, self:entrance())
	end
end

function SpecialRoom:restoreFromBundle(bundle: any)
	Room.restoreFromBundle(self, bundle)
	if bundle:contains(ENTRANCE) then
		self._entrance = bundle:get(ENTRANCE)
	end
end

--9 special rooms which give equipment more often than consumables (or as often as)
local EQUIP_SPECIALS: any = Class.make(J.ArrayList)

--10 special rooms which give consumables more often than equipment
--note that alchemy rooms are spawned separately
local CONSUMABLE_SPECIALS: any = Class.make(J.ArrayList)

--only one special that uses crystal keys per floor
SpecialRoom.CRYSTAL_KEY_SPECIALS = Class.make(J.ArrayList)

--only one special that generates a potion per floor
local POTION_SPAWN_ROOMS: any = Class.make(J.ArrayList)

local filled = false
local function fillLists()
	if filled then
		return
	end
	filled = true
	EQUIP_SPECIALS:addAll(
		J.Arrays.asList(
			J.WeakFloorRoom,
			J.CryptRoom,
			J.PoolRoom,
			J.ArmoryRoom,
			J.SentryRoom,
			J.StatueRoom,
			J.CrystalVaultRoom,
			J.CrystalChoiceRoom,
			J.SacrificeRoom
		)
	)
	CONSUMABLE_SPECIALS:addAll(
		J.Arrays.asList(
			J.RunestoneRoom,
			J.GardenRoom,
			J.LibraryRoom,
			J.StorageRoom,
			J.TreasuryRoom,
			J.MagicWellRoom,
			J.ToxicGasRoom,
			J.MagicalFireRoom,
			J.TrapsRoom,
			J.CrystalPathRoom
		)
	)
	SpecialRoom.CRYSTAL_KEY_SPECIALS:addAll(
		J.Arrays.asList(J.PitRoom, J.CrystalVaultRoom, J.CrystalChoiceRoom, J.CrystalPathRoom)
	)
	POTION_SPAWN_ROOMS:addAll(
		J.Arrays.asList(J.PoolRoom, J.SentryRoom, J.StorageRoom, J.ToxicGasRoom, J.MagicalFireRoom, J.TrapsRoom)
	)
end

SpecialRoom.runSpecials = Class.make(J.ArrayList)
SpecialRoom.floorSpecials = Class.make(J.ArrayList)

local pitNeededDepth = -1

function SpecialRoom.initForRun()
	fillLists()
	local Random = J.Random
	SpecialRoom.runSpecials = Class.make(J.ArrayList)

	local runEquipSpecials = EQUIP_SPECIALS:clone()
	local runConsSpecials = CONSUMABLE_SPECIALS:clone()

	Random.shuffleList(runEquipSpecials)
	Random.shuffleList(runConsSpecials)

	-- TODO currently always a consumable special first as there's 1 more of them, adjust as needed if adding more
	SpecialRoom.runSpecials:add(runConsSpecials:removeAt(0))

	while not runEquipSpecials:isEmpty() or not runConsSpecials:isEmpty() do
		if not runEquipSpecials:isEmpty() then
			SpecialRoom.runSpecials:add(runEquipSpecials:removeAt(0))
		end
		if not runConsSpecials:isEmpty() then
			SpecialRoom.runSpecials:add(runConsSpecials:removeAt(0))
		end
	end

	pitNeededDepth = -1
end

function SpecialRoom.initForFloor()
	fillLists()
	local Dungeon = J.Dungeon
	SpecialRoom.floorSpecials = SpecialRoom.runSpecials:clone()

	--laboratory rooms spawn on floor 3 or 4 each chapter
	if Dungeon.labRoomNeeded() then
		Dungeon.LimitedDrops.LAB_ROOM.count += 1
		SpecialRoom.floorSpecials:add(0, J.LaboratoryRoom)
	end
end

local function useType(typ: any)
	local floorSpecials = SpecialRoom.floorSpecials
	floorSpecials:remove(typ)
	if SpecialRoom.CRYSTAL_KEY_SPECIALS:contains(typ) then
		floorSpecials:removeAll(SpecialRoom.CRYSTAL_KEY_SPECIALS)
	end
	if POTION_SPAWN_ROOMS:contains(typ) then
		floorSpecials:removeAll(POTION_SPAWN_ROOMS)
	end
	if SpecialRoom.runSpecials:remove(typ) then
		SpecialRoom.runSpecials:add(typ)
	end
end

function SpecialRoom.resetPitRoom(depth: number)
	if pitNeededDepth == depth then
		pitNeededDepth = -1
	end
end

function SpecialRoom.createRoom(): any
	fillLists()
	local Dungeon = J.Dungeon
	if Dungeon.depth == pitNeededDepth then
		pitNeededDepth = -1

		useType(J.PitRoom)
		return Class.make(J.PitRoom)
	elseif SpecialRoom.floorSpecials:contains(J.LaboratoryRoom) then
		useType(J.LaboratoryRoom)
		return Class.make(J.LaboratoryRoom)
	else
		if Dungeon.bossLevel(Dungeon.depth + 1) then
			SpecialRoom.floorSpecials:remove(J.WeakFloorRoom)
		end

		--60% chance for front of queue, 30% chance for next, 10% for one after that
		local index = J.Random.chances(JArray.of(6, 3, 1))
		while index >= SpecialRoom.floorSpecials:size() do
			index -= 1
		end

		local r = Class.instantiate(SpecialRoom.floorSpecials:get(index))

		if Class.isA(r, J.WeakFloorRoom) then
			pitNeededDepth = Dungeon.depth + 1
		end

		useType(Class.of(r))
		return r
	end
end

local ROOMS = "special_rooms"
local PIT = "pit_needed"

function SpecialRoom.restoreRoomsFromBundle(bundle: any)
	fillLists()
	SpecialRoom.runSpecials:clear()
	if bundle:contains(ROOMS) then
		for _, typ in bundle:getClassArray(ROOMS) do
			SpecialRoom.runSpecials:add(typ)
		end
	else
		SpecialRoom.initForRun()
		J.ShatteredPixelDungeon.reportException("Exception: specials array didn't exist!")
	end
	pitNeededDepth = bundle:getInt(PIT)
end

function SpecialRoom.storeRoomsInBundle(bundle: any)
	bundle:put(ROOMS, SpecialRoom.runSpecials:toArray())
	bundle:put(PIT, pitNeededDepth)
end

return SpecialRoom
