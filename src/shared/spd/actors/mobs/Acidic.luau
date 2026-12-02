-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Acidic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/halls_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Scorpio = J.Scorpio
local Acidic = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Acidic", Scorpio)

function Acidic:init()
	Scorpio.init(self)
	self.spriteClass = J.AcidicSprite

	self._properties:add(J.Char.Property.ACIDIC)

	self.loot = J.PotionOfExperience
	self._lootChance = 1
end

function Acidic:attackProc(enemy: any, damage: number): number
	local Ooze = J.Ooze
	J.Buff.affect(enemy, Ooze):set(Ooze.DURATION)
	return Scorpio.attackProc(self, enemy, damage)
end

function Acidic:defenseProc(enemy: any, damage: number): number
	if J.Dungeon.level:adjacent(self.pos, enemy.pos) then
		local Ooze = J.Ooze
		J.Buff.affect(enemy, Ooze):set(Ooze.DURATION)
	end
	return Scorpio.defenseProc(self, enemy, damage)
end

function Acidic:createLoot(): any
	return Class.make(J.PotionOfExperience)
end

return Acidic
