-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/DM100.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- With its nested LightningBolt (DM100.LightningBolt). Checked by tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local DM100 = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM100", Mob)

local TIME_TO_ZAP = 1

function DM100:init()
	Mob.init(self)
	self.spriteClass = J.DM100Sprite

	self.HT = 20
	self.HP = self.HT
	self._defenseSkill = 8

	self.EXP = 6
	self.maxLvl = 13

	self.loot = J.Generator.Category.SCROLL
	self._lootChance = f32(0.25)

	local Property = J.Char.Property
	self._properties:add(Property.ELECTRIC)
	self._properties:add(Property.INORGANIC)
end

function DM100:damageRoll(): number
	return J.Random.NormalIntRange(2, 8)
end

function DM100:attackSkill(_target: any): number
	return 11
end

function DM100:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 4)
end

function DM100:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Mob.canAttack(self, enemy)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
end

--used so resistances can differentiate between melee and magical attacks
local LightningBolt = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.DM100$LightningBolt")
DM100.LightningBolt = LightningBolt

function DM100:doAttack(enemy: any): boolean
	local Dungeon = J.Dungeon
	local Ballistica = J.Ballistica

	if
		Dungeon.level:adjacent(self.pos, enemy.pos)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos ~= enemy.pos
	then
		return Mob.doAttack(self, enemy)
	else
		self:spend(TIME_TO_ZAP)

		J.Invisibility.dispel(self)
		if J.Char.hit(self, enemy, true) then
			local dmg = J.Random.NormalIntRange(3, 10)
			dmg = Jm.round(f32(dmg * J.AscensionChallenge.statModifier(self)))
			enemy:damage(dmg, Class.make(LightningBolt))

			if enemy.sprite.visible then
				enemy.sprite:centerEmitter():burst(J.SparkParticle.FACTORY, 3)
				enemy.sprite:flash()
			end

			if enemy == Dungeon.hero then
				J.PixelScene.shake(2, f32(0.3))

				if not enemy:isAlive() then
					J.Badges.validateDeathFromEnemyMagic()
					Dungeon.fail(self)
					J.GLog.n(J.Messages.get(self, "zap_kill"))
				end
			end
		else
			enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
		end

		if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
			self.sprite:zap(enemy.pos)
			return false
		else
			return true
		end
	end
end

return DM100
