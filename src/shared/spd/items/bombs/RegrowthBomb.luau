-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/RegrowthBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local RegrowthBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.RegrowthBomb", Bomb)

-- GameScene.add(Blob.seed(cell, amount, X.class)): the blob is an actor whether or not a scene
-- shows it
local function seedBlob(cell: number, amount: number, blobClass: any)
	local gas = J.Blob.seed(cell, amount, blobClass)
	J.GameScene.add(gas)
end

function RegrowthBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.REGROWTH_BOMB or 0
end

function RegrowthBomb:explodesDestructively(): boolean
	return false
end

function RegrowthBomb:explosionRange(): number
	return 3
end

function RegrowthBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Random = J.Random
	if Dungeon.level.heroFOV[cell] then
		J.Splash.at(cell, 0x00FF00, 30)
	end

	local plantCandidates = Class.make(J.ArrayList)

	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			local ch = J.Actor.findChar(i)
			local t = Dungeon.level.map[i]
			if ch ~= nil then
				if ch.alignment == Dungeon.hero.alignment then
					--same as a healing potion
					J.PotionOfHealing.cure(ch)
					J.PotionOfHealing.heal(ch)
				end
			elseif
				(
					t == Terrain.EMPTY
					or t == Terrain.EMPTY_DECO
					or t == Terrain.EMBERS
					or t == Terrain.GRASS
					or t == Terrain.FURROWED_GRASS
					or t == Terrain.HIGH_GRASS
				) and Dungeon.level.plants:get(i) == nil
			then
				plantCandidates:add(i)
			end
			seedBlob(i, 10, J.Regrowth)
		end
	end

	local plants = Random.chances(J.JArray.of(0, 0, 2, 1))

	local Generator = J.Generator
	for _ = 0, plants - 1 do
		local plantPos = Random.element(plantCandidates)
		if plantPos ~= nil then
			Dungeon.level:plant(Generator.randomUsingDefaults(Generator.Category.SEED), plantPos)
			plantCandidates:remove(plantPos)
		end
	end

	local plantPos = Random.element(plantCandidates)
	if plantPos ~= nil then
		local plant
		local r = Random.chances(J.JArray.of(0, 6, 3, 1))
		if r == 2 then
			plant = Class.make(J.WandOfRegrowth.Seedpod.Seed)
		elseif r == 3 then
			plant = Class.make(J.Starflower.Seed)
		else --case 1: default:
			plant = Class.make(J.WandOfRegrowth.Dewcatcher.Seed)
		end
		Dungeon.level:plant(plant, plantPos)
	end
end

function RegrowthBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

return RegrowthBomb
