-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Gnoll.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Gnoll = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Gnoll", Mob)

function Gnoll:init()
	Mob.init(self)
	self.spriteClass = J.GnollSprite

	self.HT = 12
	self.HP = self.HT
	self._defenseSkill = 4

	self.EXP = 2
	self.maxLvl = 8

	self.loot = J.Gold
	self._lootChance = f32(0.5)
end

function Gnoll:damageRoll(): number
	return J.Random.NormalIntRange(1, 6)
end

function Gnoll:attackSkill(_target: any): number
	return 10
end

function Gnoll:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 2)
end

return Gnoll
