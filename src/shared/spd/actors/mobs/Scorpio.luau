-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Scorpio.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/halls_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Mob = J.Mob
local Scorpio = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Scorpio", Mob)

function Scorpio:init()
	Mob.init(self)
	self.spriteClass = J.ScorpioSprite

	self.HT = 110
	self.HP = self.HT
	self._defenseSkill = 24
	self.viewDistance = J.Light.DISTANCE

	self.EXP = 14
	self.maxLvl = 27

	self.loot = J.Generator.Category.POTION
	self._lootChance = f32(0.5)

	self._properties:add(J.Char.Property.DEMONIC)
end

function Scorpio:damageRoll(): number
	return J.Random.NormalIntRange(30, 40)
end

function Scorpio:attackSkill(_target: any): number
	return 36
end

function Scorpio:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 16)
end

function Scorpio:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return not J.Dungeon.level:adjacent(self.pos, enemy.pos)
		and (
			Mob.canAttack(self, enemy)
			or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.PROJECTILE).collisionPos == enemy.pos
		)
end

function Scorpio:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)
	if J.Random.Int(2) == 0 then
		local Cripple = J.Cripple
		J.Buff.prolong(enemy, Cripple, Cripple.DURATION)
	end

	return damage
end

function Scorpio:getCloser(target: number): boolean
	if self.state == self.HUNTING then
		return self.enemySeen and self:getFurther(target)
	else
		return Mob.getCloser(self, target)
	end
end

function Scorpio:aggro(ch: any)
	--cannot be aggroed to something it can't see
	--skip this check if FOV isn't initialized
	if
		ch == nil
		or self.fieldOfView == nil
		or self.fieldOfView.length ~= J.Dungeon.level:length()
		or self.fieldOfView[ch.pos]
	then
		Mob.aggro(self, ch)
	end
end

function Scorpio:createLoot(): any
	local PotionOfHealing, PotionOfStrength = J.PotionOfHealing, J.PotionOfStrength
	local loot
	repeat
		-- Random.oneOf(T...) given the array: one Int(length) draw, as element(T[])
		loot = J.Random.element(J.Generator.Category.POTION.classes)
	until not (loot == PotionOfHealing or loot == PotionOfStrength)

	return J.Item.newInstance(loot)
end

return Scorpio
