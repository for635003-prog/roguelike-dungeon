-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/RotLasher.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Waiting (a Wandering) is `RotLasher.Waiting` (docs/PORTING.md section 9, Mob's
-- states). Checked by tests/spec/prison_mobs.spec.luau and, as the rot garden places it, by the
-- levelgen fixtures.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local RotLasher = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RotLasher", Mob)

local Waiting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.RotLasher$Waiting", Mob.Wandering))
RotLasher.Waiting = Waiting

function RotLasher:init()
	Mob.init(self)
	self.spriteClass = J.RotLasherSprite

	self.HT = 80
	self.HP = self.HT
	self._defenseSkill = 0

	self.EXP = 1

	self.loot = J.Generator.Category.SEED
	self._lootChance = f32(0.75)

	self.WANDERING = Class.make(Waiting, self)
	self.state = self.WANDERING
	self.viewDistance = 1

	local Property = J.Char.Property
	self._properties:add(Property.IMMOVABLE)
	self._properties:add(Property.MINIBOSS)

	self.immunities:add(J.ToxicGas)
end

function RotLasher:act(): boolean
	if self.HP < self.HT and (self.enemy == nil or not J.Dungeon.level:adjacent(self.pos, self.enemy.pos)) then
		self.sprite:showStatusWithIcon(
			J.CharSprite.POSITIVE,
			tostring(math.min(5, self.HT - self.HP)),
			J.FloatingText.HEALING
		)
		self.HP = math.min(self.HT, self.HP + 5)
	end
	return Mob.act(self)
end

function RotLasher:damage(dmg: number, src: any)
	if Class.isA(src, J.Burning) then
		self:destroy()
		self.sprite:die()
	else
		Mob.damage(self, dmg, src)
	end
end

function RotLasher:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if dmgMulti == nil then
		return self:attack(enemy, 1, 0, 1)
	end
	if enemy == J.Dungeon.hero then
		J.Statistics.questScores[1] -= 100
	end
	return Mob.attack(self, enemy, dmgMulti, dmgBonus, accMulti)
end

function RotLasher:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)
	J.Buff.affect(enemy, J.Cripple, 2)
	return Mob.attackProc(self, enemy, damage)
end

function RotLasher:reset(): boolean
	return true
end

function RotLasher:getCloser(_target: number): boolean
	return false
end

function RotLasher:getFurther(_target: number): boolean
	return false
end

function RotLasher:damageRoll(): number
	return J.Random.NormalIntRange(10, 20)
end

function RotLasher:attackSkill(_target: any): number
	return 25
end

function RotLasher:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 8)
end

-- ---------- RotLasher.Waiting (private) ----------

function Waiting:noticeEnemy(): boolean
	self.mob:spend(J.Actor.TICK)
	return Mob.Wandering.noticeEnemy(self)
end

return RotLasher
