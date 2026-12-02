-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/vault/VaultRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private statics rooms and chances are VaultRoom._rooms and
-- VaultRoom._chances. Checked against the original's vault by tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local VaultRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.vault.VaultRoom", StandardRoom)

--always 'large', with a static size of 9x9 internally

function VaultRoom:sizeCatProbs(): any
	return JArray.of(0, 1, 0)
end

function VaultRoom:minHeight(): number
	return 11
end
function VaultRoom:maxHeight(): number
	return 11
end

function VaultRoom:minWidth(): number
	return 11
end
function VaultRoom:maxWidth(): number
	return 11
end

-- no merging by default, maybe allow this in some specific cases?
function VaultRoom:canMerge(_l: any, _other: any, _p: any, _mergeTerrain: number): boolean
	return false
end

function VaultRoom:sizeFactor(): number
	return 1
end

function VaultRoom.__clinit()
	local rooms = Class.make(J.ArrayList)
	rooms:add(J.VaultRingRoom)
	rooms:add(J.VaultCrossRoom)
	rooms:add(J.VaultQuadrantsRoom)
	rooms:add(J.VaultRingsRoom)
	rooms:add(J.VaultEnemyCenterRoom)

	rooms:add(J.VaultHallwayRoom)
	rooms:add(J.VaultLongRingsRoom)
	--tokens room is guaranteed and added in VaultLevel

	rooms:add(J.VaultCircleRoom)
	rooms:add(J.VaultAlternatingFireRoom)
	rooms:add(J.VaultLasersRoom)
	-- a simple enemy treasure room is also always generated
	VaultRoom._rooms = rooms
end

VaultRoom._chances = JArray.new(0, 0)

function VaultRoom.setupChances()
	VaultRoom._chances = JArray.of(2, 2, 2, 2, 2, 1, 1, 1, 1, 1)
end

function VaultRoom.createRoom(): any
	local Random = J.Random
	local idx = Random.chances(VaultRoom._chances)
	if idx == -1 then
		VaultRoom.setupChances()
		idx = Random.chances(VaultRoom._chances)
	end
	VaultRoom._chances[idx] -= 1
	return J.Reflection.newInstance(VaultRoom._rooms:get(idx))
end

return VaultRoom
