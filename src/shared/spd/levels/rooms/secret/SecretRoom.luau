-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The public static runSecrets is a field of the class; the private statics are locals here.
-- ALL_SECRETS names subclasses, which load this module while they are loading, so it is filled the
-- first time initForRun or createRoom needs it instead of in __clinit (see StandardRoom). Float
-- arithmetic is rounded to float32 as the original's is. Checked against the compiled original by
-- tests/spec/rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32
local fmod = math.fmod

local SpecialRoom = J.SpecialRoom
local SecretRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretRoom", SpecialRoom)

local ALL_SECRETS: any = nil
local function allSecrets(): any
	if ALL_SECRETS == nil then
		ALL_SECRETS = J.Arrays.asList(
			J.SecretGardenRoom,
			J.SecretLaboratoryRoom,
			J.SecretLibraryRoom,
			J.SecretLarderRoom,
			J.SecretWellRoom,
			J.SecretRunestoneRoom,
			J.SecretArtilleryRoom,
			J.SecretChestChasmRoom,
			J.SecretHoneypotRoom,
			J.SecretHoardRoom,
			J.SecretMazeRoom,
			J.SecretSummoningRoom
		)
	end
	return ALL_SECRETS
end

SecretRoom.runSecrets = Class.make(J.ArrayList)

--this is the number of secret rooms per region (whole value),
-- plus the chance for an extra secret room (fractional value)
local baseRegionSecrets = JArray.of(2, 2.25, 2.5, 2.75, 3.0)
local regionSecretsThisRun = JArray.new(5, 0)

function SecretRoom.initForRun()
	local Random = J.Random
	local regionChances = JArray.clone(baseRegionSecrets)

	for i = 0, regionSecretsThisRun.length - 1 do
		regionSecretsThisRun[i] = Jm.toInt(regionChances[i])
		if Random.Float() < fmod(regionChances[i], 1) then
			regionSecretsThisRun[i] += 1
		end
	end

	SecretRoom.runSecrets = Class.make(J.ArrayList, allSecrets())
	Random.shuffleList(SecretRoom.runSecrets)
end

function SecretRoom.secretsForFloor(depth: number): number
	if depth == 1 then
		return 0
	end

	local region = depth // 5
	local floor = depth % 5

	local floorsLeft = 5 - floor

	local secrets
	if floorsLeft == 0 then
		secrets = regionSecretsThisRun[region]
	else
		secrets = f32(regionSecretsThisRun[region] / floorsLeft)
		if J.Random.Float() < fmod(secrets, 1) then
			secrets = math.ceil(secrets)
		else
			secrets = math.floor(secrets)
		end
	end

	regionSecretsThisRun[region] -= Jm.toInt(secrets)
	return Jm.toInt(secrets)
end

function SecretRoom.createRoom(): any
	local runSecrets = SecretRoom.runSecrets

	--60% chance for front of queue, 30% chance for next, 10% for one after that
	local index = J.Random.chances(JArray.of(6, 3, 1))
	while index >= runSecrets:size() do
		index -= 1
	end

	local r = Class.instantiate(runSecrets:get(index))

	runSecrets:add(runSecrets:removeAt(index))

	return r
end

local ROOMS = "secret_rooms"
local REGIONS = "region_secrets"

function SecretRoom.restoreRoomsFromBundle(bundle: any)
	SecretRoom.runSecrets:clear()
	if bundle:contains(ROOMS) then
		for _, typ in bundle:getClassArray(ROOMS) do
			if typ ~= nil then
				SecretRoom.runSecrets:add(typ)
			end
		end
		regionSecretsThisRun = bundle:getIntArray(REGIONS)
	else
		SecretRoom.initForRun()
		J.ShatteredPixelDungeon.reportException("Exception: secrets array didn't exist!")
	end
end

function SecretRoom.storeRoomsInBundle(bundle: any)
	bundle:put(ROOMS, SecretRoom.runSecrets:toArray())
	bundle:put(REGIONS, regionSecretsThisRun)
end

return SecretRoom
