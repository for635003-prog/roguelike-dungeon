-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/MossyClump.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- overrideNormalLevelChance() and overrideNormalLevelChance(level) are one function: no level is
-- the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local MossyClump = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.MossyClump", Trinket)

function MossyClump:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.MOSSY_CLUMP or 0

	--true for grass, false for water
	--ensures a little consistency of RNG
	self.levelFeels = Class.make(J.ArrayList)
	self.shuffles = 0
end

function MossyClump:upgradeEnergyCost(): number
	--6 -> 10(16) -> 15(31) -> 20(51)
	return 10 + 5 * self:level()
end

function MossyClump:statsDesc(): string
	local Messages = J.Messages
	local Jm = J.Jm
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Jm.toInt(f32(100 * MossyClump.overrideNormalLevelChance(self:buffedLvl())))
		)
	else
		return Messages.get(self, "typical_stats_desc", Jm.toInt(f32(100 * MossyClump.overrideNormalLevelChance(0))))
	end
end

function MossyClump.overrideNormalLevelChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(MossyClump)
	end
	if level == -1 then
		return 0
	else
		return f32(f32(0.25) + f32(f32(0.25) * (level :: number)))
	end
end

function MossyClump.getNextFeeling(): any
	local Dungeon = J.Dungeon
	local Feeling = J.Level.Feeling
	local clump = Dungeon.hero.belongings:getItem(MossyClump)
	if clump == nil then
		return Feeling.NONE
	end
	if clump.levelFeels:isEmpty() then
		local Random = J.Random
		Random.pushGenerator(Dungeon.seed + 1)
		clump.levelFeels:add(true)
		clump.levelFeels:add(true)
		clump.levelFeels:add(false)
		clump.levelFeels:add(false)
		clump.levelFeels:add(false)
		clump.levelFeels:add(false)
		for _ = 0, clump.shuffles do
			Random.shuffleList(clump.levelFeels)
		end
		clump.shuffles += 1
		Random.popGenerator()
	end

	return if clump.levelFeels:removeAt(0) then Feeling.GRASS else Feeling.WATER
end

local FEELS = "feels"
local SHUFFLES = "shuffles"

function MossyClump:storeInBundle(bundle: any)
	Trinket.storeInBundle(self, bundle)
	if not self.levelFeels:isEmpty() then
		local storeFeels = J.JArray.new(self.levelFeels:size(), false)
		for i = 0, storeFeels.length - 1 do
			storeFeels[i] = self.levelFeels:get(i)
		end
		bundle:put(FEELS, storeFeels)
	end
	bundle:put(SHUFFLES, self.shuffles)
end

function MossyClump:restoreFromBundle(bundle: any)
	Trinket.restoreFromBundle(self, bundle)
	self.levelFeels:clear()
	if bundle:contains(FEELS) then
		for _, b in bundle:getBooleanArray(FEELS) do
			self.levelFeels:add(b)
		end
	end
	self.shuffles = bundle:getInt(SHUFFLES)
end

return MossyClump
