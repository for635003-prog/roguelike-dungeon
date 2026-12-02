-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Bat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Bat = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bat", Mob)

function Bat:init()
	Mob.init(self)
	self.spriteClass = J.BatSprite

	self.HT = 30
	self.HP = self.HT
	self._defenseSkill = 15
	self.baseSpeed = 2

	self.EXP = 7
	self.maxLvl = 15

	self.flying = true

	self.loot = J.PotionOfHealing
	self._lootChance = f32(0.1667) --by default, see lootChance()
end

function Bat:damageRoll(): number
	return J.Random.NormalIntRange(5, 18)
end

function Bat:attackSkill(_target: any): number
	return 16
end

function Bat:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 4)
end

function Bat:die(cause: any)
	self.flying = false
	Mob.die(self, cause)
end

function Bat:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)
	local reg = math.min(damage - 4, self.HT - self.HP)

	if reg > 0 then
		self.HP += reg
		self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(reg), J.FloatingText.HEALING)
	end

	return damage
end

function Bat:lootChance(): number
	return f32(Mob.lootChance(self) * f32(f32(7 - J.Dungeon.LimitedDrops.BAT_HP.count) / 7))
end

function Bat:createLoot(): any
	J.Dungeon.LimitedDrops.BAT_HP.count += 1
	return Mob.createLoot(self)
end

return Bat
