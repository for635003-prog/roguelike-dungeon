-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Slime.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Slime = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Slime", Mob)

local function statModifier(ch: any): number
	return J.AscensionChallenge.statModifier(ch)
end

function Slime:init()
	Mob.init(self)
	self.spriteClass = J.SlimeSprite

	self.HT = 20
	self.HP = self.HT
	self._defenseSkill = 5

	self.EXP = 4
	self.maxLvl = 9

	self._lootChance = f32(0.2) --by default, see lootChance()
end

function Slime:damageRoll(): number
	return J.Random.NormalIntRange(2, 5)
end

function Slime:attackSkill(_target: any): number
	return 12
end

function Slime:damage(dmg: number, src: any)
	local scaleFactor = statModifier(self)
	local scaledDmg = f32(dmg / scaleFactor)
	if scaledDmg >= 5 then
		--takes 5/6/7/8/9/10 dmg at 5/7/10/14/19/25 incoming dmg
		scaledDmg = f32(4 + f32(f32(math.sqrt(f32(f32(8 * f32(scaledDmg - 4)) + 1)) - 1) / 2))
	end
	dmg = Jm.toInt(f32(scaledDmg * statModifier(self)))
	Mob.damage(self, dmg, src)
end

function Slime:lootChance(): number
	--each drop makes future drops 1/4 as likely
	-- so loot chance looks like: 1/5, 1/20, 1/80, 1/320, etc.
	return f32(Mob.lootChance(self) * f32(f32(1 / f32(4)) ^ J.Dungeon.LimitedDrops.SLIME_WEP.count))
end

function Slime:createLoot(): any
	local Generator = J.Generator
	J.Dungeon.LimitedDrops.SLIME_WEP.count += 1
	local _c = Generator.Category.WEP_T2
	local w = Generator.randomUsingDefaults(Generator.Category.WEP_T2)
	w:level(0)
	return w
end

return Slime
