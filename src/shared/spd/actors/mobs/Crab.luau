-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Crab.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Crab = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Crab", Mob)

function Crab:init()
	Mob.init(self)
	self.spriteClass = J.CrabSprite

	self.HT = 15
	self.HP = self.HT
	self._defenseSkill = 5
	self.baseSpeed = 2

	self.EXP = 4
	self.maxLvl = 9

	self.loot = J.MysteryMeat
	self._lootChance = f32(0.167)
end

function Crab:damageRoll(): number
	return J.Random.NormalIntRange(1, 7)
end

function Crab:attackSkill(_target: any): number
	return 12
end

function Crab:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 4)
end

return Crab
