-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/TrapMechanism.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local TrapMechanism = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.TrapMechanism", Trinket)

function TrapMechanism:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.TRAP_MECHANISM or 0

	--true for traps, false for chasm
	--ensures a little consistency of RNG
	self.levelFeels = Class.make(J.ArrayList)
	self.shuffles = 0
end

function TrapMechanism:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function TrapMechanism:statsDesc(): string
	local Messages = J.Messages
	local Jm = J.Jm
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Jm.toInt(f32(100 * TrapMechanism.overrideNormalLevelChance(self:buffedLvl()))),
			Jm.toInt(f32(100 * TrapMechanism.revealHiddenTrapChance(self:buffedLvl())))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Jm.toInt(f32(100 * TrapMechanism.overrideNormalLevelChance(0))),
			Jm.toInt(f32(100 * TrapMechanism.revealHiddenTrapChance(0)))
		)
	end
end

function TrapMechanism.overrideNormalLevelChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(TrapMechanism)
	end
	if level == -1 then
		return 0
	else
		return f32(f32(0.25) + f32(f32(0.25) * (level :: number)))
	end
end

function TrapMechanism.revealHiddenTrapChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(TrapMechanism)
	end
	if level == -1 then
		return 0
	else
		return f32(f32(0.1) + f32(f32(0.1) * (level :: number)))
	end
end

function TrapMechanism.getNextFeeling(): any
	local Dungeon = J.Dungeon
	local Feeling = J.Level.Feeling
	local mech = Dungeon.hero.belongings:getItem(TrapMechanism)
	if mech == nil then
		return Feeling.NONE
	end
	if mech.levelFeels:isEmpty() then
		local Random = J.Random
		Random.pushGenerator(Dungeon.seed + 1)
		mech.levelFeels:add(true)
		mech.levelFeels:add(true)
		mech.levelFeels:add(true)
		mech.levelFeels:add(false)
		mech.levelFeels:add(false)
		mech.levelFeels:add(false)
		for _ = 0, mech.shuffles do
			Random.shuffleList(mech.levelFeels)
		end
		mech.shuffles += 1
		Random.popGenerator()
	end

	return if mech.levelFeels:removeAt(0) then Feeling.TRAPS else Feeling.CHASM
end

local FEELS = "feels"
local SHUFFLES = "shuffles"

function TrapMechanism:storeInBundle(bundle: any)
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

function TrapMechanism:restoreFromBundle(bundle: any)
	Trinket.restoreFromBundle(self, bundle)
	self.levelFeels:clear()
	if bundle:contains(FEELS) then
		for _, b in bundle:getBooleanArray(FEELS) do
			self.levelFeels:add(b)
		end
	end
	self.shuffles = bundle:getInt(SHUFFLES)
end

return TrapMechanism
