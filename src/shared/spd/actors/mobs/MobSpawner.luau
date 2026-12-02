-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/MobSpawner.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Actor = J.Actor
local MobSpawner = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.MobSpawner", Actor)

-- RatSkull.exoticChanceMultiplier()
local function exoticChanceMultiplier(): number
	local RatSkull = J.RatSkull
	return RatSkull.exoticChanceMultiplier()
end

-- Elemental.random() (Elemental.java:604)
local function elementalRandom(): any
	return J.Elemental.random()
end

local function list(...: any): any
	return J.ArrayList.of(...)
end

function MobSpawner:init()
	Actor.init(self)
	self._actPriority = Actor.BUFF_PRIO --as if it were a buff.
end

function MobSpawner:act(): boolean
	local Dungeon = J.Dungeon
	if Dungeon.level:mobCount() < Dungeon.level:mobLimit() then
		--must spawn a mob in at least a 12 tile path away, no spawn during duelist challenge either
		if Dungeon.hero:buff(J.Challenge.DuelParticipant) == nil and Dungeon.level:spawnMob(12) then
			self:spend(Dungeon.level:respawnCooldown())
		else
			--try again in 1 turn
			self:spend(Actor.TICK)
		end
	else
		self:spend(Dungeon.level:respawnCooldown())
	end

	return true
end

function MobSpawner:resetCooldown()
	self:spend(-self:cooldown())
	self:spend(J.Dungeon.level:respawnCooldown())
end

function MobSpawner.getMobRotation(depth: number): any
	local mobs = MobSpawner.standardMobRotation(depth)
	MobSpawner.addRareMobs(depth, mobs)
	MobSpawner.swapMobAlts(mobs)
	J.Random.shuffleList(mobs)
	return mobs
end

--returns a rotation of standard mobs, unshuffled.
function MobSpawner.standardMobRotation(depth: number): any
	if depth == 2 then
		--2x rat, 1x snake, 2x gnoll
		return list(J.Rat, J.Rat, J.Snake, J.Gnoll, J.Gnoll)
	elseif depth == 3 then
		--1x rat, 1x snake, 3x gnoll, 1x swarm, 1x crab
		return list(J.Rat, J.Snake, J.Gnoll, J.Gnoll, J.Gnoll, J.Swarm, J.Crab)
	elseif depth == 4 or depth == 5 then
		--1x gnoll, 1x swarm, 2x crab, 2x slime
		return list(J.Gnoll, J.Swarm, J.Crab, J.Crab, J.Slime, J.Slime)

	-- Prison
	elseif depth == 6 then
		--3x skeleton, 1x thief, 1x swarm
		local Skeleton = J.Skeleton
		return list(Skeleton, Skeleton, Skeleton, J.Thief, J.Swarm)
	elseif depth == 7 then
		--3x skeleton, 1x thief, 1x DM-100, 1x guard
		local Skeleton = J.Skeleton
		return list(Skeleton, Skeleton, Skeleton, J.Thief, J.DM100, J.Guard)
	elseif depth == 8 then
		--2x skeleton, 1x thief, 2x DM-100, 2x guard, 1x necromancer
		local Skeleton, DM100, Guard = J.Skeleton, J.DM100, J.Guard
		return list(Skeleton, Skeleton, J.Thief, DM100, DM100, Guard, Guard, J.Necromancer)
	elseif depth == 9 or depth == 10 then
		--1x skeleton, 1x thief, 2x DM-100, 2x guard, 2x necromancer
		local DM100, Guard, Necromancer = J.DM100, J.Guard, J.Necromancer
		return list(J.Skeleton, J.Thief, DM100, DM100, Guard, Guard, Necromancer, Necromancer)

	-- Caves
	elseif depth == 11 then
		--3x bat, 1x brute, 1x shaman
		local Bat = J.Bat
		return list(Bat, Bat, Bat, J.Brute, J.Shaman.random())
	elseif depth == 12 then
		--2x bat, 2x brute, 1x shaman, 1x spinner
		local Bat, Brute = J.Bat, J.Brute
		local a, b, c, d = Bat, Bat, Brute, Brute
		return list(a, b, c, d, J.Shaman.random(), J.Spinner)
	elseif depth == 13 then
		--1x bat, 2x brute, 2x shaman, 2x spinner, 1x DM-200
		local Brute, Spinner = J.Brute, J.Spinner
		local s1 = J.Shaman.random()
		local s2 = J.Shaman.random()
		return list(J.Bat, Brute, Brute, s1, s2, Spinner, Spinner, J.DM200)
	elseif depth == 14 or depth == 15 then
		--1x bat, 1x brute, 2x shaman, 2x spinner, 2x DM-300
		local Spinner, DM200 = J.Spinner, J.DM200
		local s1 = J.Shaman.random()
		local s2 = J.Shaman.random()
		return list(J.Bat, J.Brute, s1, s2, Spinner, Spinner, DM200, DM200)

	-- City
	elseif depth == 16 then
		--3x ghoul, 1x elemental, 1x warlock
		local Ghoul = J.Ghoul
		return list(Ghoul, Ghoul, Ghoul, elementalRandom(), J.Warlock)
	elseif depth == 17 then
		--1x ghoul, 2x elemental, 1x warlock, 1x monk
		local e1 = elementalRandom()
		local e2 = elementalRandom()
		return list(J.Ghoul, e1, e2, J.Warlock, J.Monk)
	elseif depth == 18 then
		--1x ghoul, 1x elemental, 2x warlock, 2x monk, 1x golem
		local Warlock, Monk = J.Warlock, J.Monk
		local e1 = elementalRandom()
		return list(J.Ghoul, e1, Warlock, Warlock, Monk, Monk, J.Golem)
	elseif depth == 19 or depth == 20 then
		--1x elemental, 2x warlock, 2x monk, 3x golem
		local Warlock, Monk, Golem = J.Warlock, J.Monk, J.Golem
		local e1 = elementalRandom()
		return list(e1, Warlock, Warlock, Monk, Monk, Golem, Golem, Golem)

	-- Halls
	elseif depth == 21 then
		--2x succubus, 1x evil eye
		local Succubus = J.Succubus
		return list(Succubus, Succubus, J.Eye)
	elseif depth == 22 then
		--1x succubus, 1x evil eye
		return list(J.Succubus, J.Eye)
	elseif depth == 23 then
		--1x succubus, 2x evil eye, 1x scorpio
		local Eye = J.Eye
		return list(J.Succubus, Eye, Eye, J.Scorpio)
	elseif depth == 24 or depth == 25 or depth == 26 then
		--1x succubus, 2x evil eye, 3x scorpio
		local Eye, Scorpio = J.Eye, J.Scorpio
		return list(J.Succubus, Eye, Eye, Scorpio, Scorpio, Scorpio)
	end

	-- Sewers: case 1 and default
	--3x rat, 1x snake
	return list(J.Rat, J.Rat, J.Rat, J.Snake)
end

--has a chance to add a rarely spawned mobs to the rotation
function MobSpawner.addRareMobs(depth: number, rotation: any)
	local Random = J.Random
	local chance = f32(0.025)
	-- Sewers
	if depth == 4 then
		if Random.Float() < chance then
			rotation:add(J.Thief)
		end
	-- Prison
	elseif depth == 9 then
		if Random.Float() < chance then
			rotation:add(J.Bat)
		end
	-- Caves
	elseif depth == 14 then
		if Random.Float() < chance then
			rotation:add(J.Ghoul)
		end
	-- City
	elseif depth == 19 then
		if Random.Float() < chance then
			rotation:add(J.Succubus)
		end
	end
end

--switches out regular mobs for their alt versions when appropriate
function MobSpawner.swapMobAlts(rotation: any)
	local Random = J.Random
	local altChance = f32(f32(1 / f32(50)) * exoticChanceMultiplier())
	for i = 0, rotation:size() - 1 do
		if Random.Float() < altChance then
			local cl = rotation:get(i)
			local alt = MobSpawner.RARE_ALTS:get(cl)
			if alt ~= nil then
				rotation:set(i, alt)
			end
		end
	end
end

MobSpawner.RARE_ALTS = nil :: any

function MobSpawner.__clinit()
	local RARE_ALTS = Class.make(J.HashMap)
	MobSpawner.RARE_ALTS = RARE_ALTS
	RARE_ALTS:put(J.Rat, J.Albino)
	RARE_ALTS:put(J.Gnoll, J.GnollExile)
	RARE_ALTS:put(J.Crab, J.HermitCrab)
	RARE_ALTS:put(J.Slime, J.CausticSlime)

	RARE_ALTS:put(J.Thief, J.Bandit)
	RARE_ALTS:put(J.Necromancer, J.SpectralNecromancer)

	RARE_ALTS:put(J.Brute, J.ArmoredBrute)
	RARE_ALTS:put(J.DM200, J.DM201)

	RARE_ALTS:put(J.Monk, J.Senior)
	--swapping to chaos elemental actually happens in Elemental.random
	RARE_ALTS:put(J.Elemental, J.Elemental.ChaosElemental)

	RARE_ALTS:put(J.Scorpio, J.Acidic)
end

return MobSpawner
