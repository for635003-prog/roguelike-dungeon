-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretLaboratoryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The private static potionChances names potion classes, so it is the local
-- potionChances(), made on first use in the original's put order (docs/PORTING.md section 9). Java
-- walks that Class-keyed HashMap in identity-hash order, which no run repeats: the draws match the
-- original's, which class each draw names cannot (section 8). Checked against the compiled
-- original by tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretLaboratoryRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretLaboratoryRoom", SecretRoom)

local POTION_CHANCES: any = nil
local function potionChances(): any
	if POTION_CHANCES == nil then
		local map = Class.make(J.HashMap)
		map:put(J.PotionOfHealing, 1)
		map:put(J.PotionOfMindVision, 2)
		map:put(J.PotionOfFrost, 3)
		map:put(J.PotionOfLiquidFlame, 3)
		map:put(J.PotionOfToxicGas, 3)
		map:put(J.PotionOfHaste, 4)
		map:put(J.PotionOfInvisibility, 4)
		map:put(J.PotionOfLevitation, 4)
		map:put(J.PotionOfParalyticGas, 4)
		map:put(J.PotionOfPurity, 4)
		map:put(J.PotionOfExperience, 6)
		POTION_CHANCES = map
	end
	return POTION_CHANCES
end

-- ExoticPotion.regToExo
local function regToExo(): any
	return J.ExoticPotion.regToExo
end

function SecretLaboratoryRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	self:entrance():set(J.Room.Door.Type.HIDDEN)

	local pot = self:center()
	Painter.set(level, pot, Terrain.ALCHEMY)

	J.Blob.seed(pot.x + level:width() * pot.y, 1, J.Alchemy, level)

	local pos
	repeat
		pos = level:pointToCell(self:random())
	until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
	level:drop(Class.make(J.EnergyCrystal):quantity(Random.IntRange(3, 5)), pos)

	repeat
		pos = level:pointToCell(self:random())
	until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
	level:drop(Class.make(J.EnergyCrystal):quantity(Random.IntRange(3, 5)), pos)

	local n = Random.IntRange(2, 3)
	local chances = Class.make(J.HashMap, potionChances())
	for _ = 0, n - 1 do
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)

		local potionCls = Random.chancesMap(chances)
		chances:put(potionCls, 0)

		local exo = regToExo()
		if exo:containsKey(potionCls) then
			if Random.Float() < J.ExoticCrystals.consumableExoticChance() then
				potionCls = exo:get(potionCls)
			end
		end

		level:drop(J.Item.newInstance(potionCls), pos)
	end
end

return SecretLaboratoryRoom
