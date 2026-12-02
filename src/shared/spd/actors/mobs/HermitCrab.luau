-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/HermitCrab.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Checked against the levelgen oracle's floors (the Crab's rare alternative) by
-- tests/spec/levelgen.spec.luau and by tests/spec/floor_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Crab = J.Crab
local HermitCrab = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.HermitCrab", Crab)

function HermitCrab:init()
	Crab.init(self)
	self.spriteClass = J.HermitCrabSprite

	self.HT = 25 --+67% HP
	self.HP = self.HT
	self.baseSpeed = 1 ---50% speed

	--3x more likely to drop meat, and drops a guaranteed armor
	self._lootChance = f32(0.5)
end

function HermitCrab:rollToDropLoot()
	Crab.rollToDropLoot(self)

	local Dungeon = J.Dungeon
	if Dungeon.hero.lvl <= self.maxLvl + 2 then
		Dungeon.level:drop(J.Generator.randomArmor(), self.pos).sprite:drop()
	end
end

function HermitCrab:drRoll(): number
	return Crab.drRoll(self) + 2 --2-6 DR total, up from 0-4
end

return HermitCrab
