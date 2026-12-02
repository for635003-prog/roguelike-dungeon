-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/features/HighGrass.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The loot chances are floats in the original, rounded to float32 here. The private static
-- freezeTrample is a local. Checked against the compiled original by
-- tests/spec/level_core.spec.luau (tools/oracle/LevelCoreOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local HighGrass = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.features.HighGrass")

local GameScene = J.GameScene

--prevents items dropped from grass, from trampling that same grass.
--yes this is a bit ugly, oh well.
local freezeTrample = false

function HighGrass.trample(level: any, pos: number)
	if freezeTrample then
		return
	end

	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Level = J.Level
	local Random = J.Random
	local Hero = J.Hero

	local ch = J.Actor.findChar(pos)

	if level.map[pos] == Terrain.FURROWED_GRASS then
		if Class.isA(ch, Hero) and ch.heroClass == J.HeroClass.HUNTRESS then
			--Do nothing
			freezeTrample = true
		else
			Level.set(pos, Terrain.GRASS)
		end
	else
		if Class.isA(ch, Hero) and ch.heroClass == J.HeroClass.HUNTRESS then
			local Talent = J.Talent
			if ch:hasTalent(Talent.BARKSKIN) then
				J.Barkskin.conditionallyAppend(ch, (ch.lvl * ch:pointsInTalent(Talent.BARKSKIN)) // 3, 1)
			end
			Level.set(pos, Terrain.FURROWED_GRASS)
			freezeTrample = true
		else
			Level.set(pos, Terrain.GRASS)
		end

		local naturalismLevel = 0

		if ch ~= nil then
			local naturalism = ch:buff(J.SandalsOfNature.Naturalism)
			if naturalism ~= nil then
				if not naturalism:isCursed() then
					naturalismLevel = naturalism:itemLevel() + 1
					naturalism:charge()
				else
					naturalismLevel = -1
				end
			end

			--berries try to drop on floors 2/3/4/6/7/8, to a max of 4/6
			if Class.isA(ch, Hero) and ch:hasTalent(J.Talent.NATURES_BOUNTY) then
				local Talent = J.Talent
				local berriesAvailable = 2 + 2 * ch:pointsInTalent(Talent.NATURES_BOUNTY)

				local dropped = J.Buff.affect(ch, Talent.NatureBerriesDropped)
				berriesAvailable -= dropped:count()

				if berriesAvailable > 0 then
					local targetFloor = 2 + 2 * ch:pointsInTalent(Talent.NATURES_BOUNTY)
					targetFloor -= berriesAvailable
					targetFloor += if targetFloor >= 5 then 3 else 2

					--If we're behind: 1/10, if we're on page: 1/30, if we're ahead: 1/90
					local droppingBerry = false
					if Dungeon.depth > targetFloor then
						droppingBerry = Random.Int(10) == 0
					elseif Dungeon.depth == targetFloor then
						droppingBerry = Random.Int(30) == 0
					elseif Dungeon.depth < targetFloor then
						droppingBerry = Random.Int(90) == 0
					end

					if droppingBerry then
						dropped:countUp(1)
						level:drop(Class.make(J.Berry), pos).sprite:drop()
					end
				end
			end
		end

		--grass gives 1/3 the normal amount of loot in fungi level
		if
			Class.isA(Dungeon.level, J.MiningLevel)
			and J.Blacksmith.Quest.Type() == J.Blacksmith.Quest.FUNGI
			and Random.Int(3) ~= 0
		then
			naturalismLevel = -1
		end

		if naturalismLevel >= 0 then
			-- Seed, scales from 1/25 to 1/9
			local lootChance = f32(1 / f32(25 - f32(naturalismLevel * 4)))

			-- absolute max drop rate is ~1/6.5 with footwear of nature, ~1/18 without
			lootChance = f32(lootChance * J.PetrifiedSeed.grassLootMultiplier())

			--vault level spawns significantly fewer seeds from grass
			if Class.isA(Dungeon.level, J.VaultLevel) then
				lootChance = f32(lootChance / 3)
			end

			if Random.Float() < lootChance then
				local Generator = J.Generator
				if Random.Float() < J.PetrifiedSeed.stoneInsteadOfSeedChance() then
					level:drop(Generator.randomUsingDefaults(Generator.Category.STONE), pos).sprite:drop()
				else
					level:drop(Generator.random(Generator.Category.SEED), pos).sprite:drop()
				end
			end

			-- Dew, scales from 1/6 to 1/4
			lootChance = f32(1 / f32(6 - f32(naturalismLevel / 2)))

			--grassy levels spawn half as much dew
			if Dungeon.level ~= nil and Dungeon.level.feeling == Level.Feeling.GRASS then
				lootChance = f32(lootChance / 2)
			end

			if Random.Float() < lootChance then
				level:drop(Class.make(J.Dewdrop), pos).sprite:drop()
			end
		end

		if ch ~= nil then
			J.Camouflage.activate(ch, ch:glyphLevel(J.Camouflage))
		end
	end

	freezeTrample = false

	if Class.isA(J.ShatteredPixelDungeon.scene(), J.GameScene) then
		GameScene.updateMap(pos)

		J.CellEmitter.get(pos):burst(J.LeafParticle.LEVEL_SPECIFIC, 4)
		if Dungeon.level.heroFOV[pos] then
			Dungeon.observe()
		end
	end
end

return HighGrass
