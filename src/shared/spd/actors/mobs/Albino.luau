-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Albino.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Rat = J.Rat
local Albino = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Albino", Rat)

function Albino:init()
	Rat.init(self)
	self.spriteClass = J.AlbinoSprite

	self.HT = 12
	self.HP = self.HT
	self.EXP = 2

	self.loot = J.MysteryMeat
	self._lootChance = 1
end

function Albino:attackProc(enemy: any, damage: number): number
	local Random = J.Random
	damage = Rat.attackProc(self, enemy, damage)
	if damage > 0 and Random.Int(2) == 0 then
		J.Buff.affect(enemy, J.Bleeding):set(Random.NormalFloat(2, 3))
	end

	return damage
end

return Albino
