-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Shaman.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole (abstract) class, with its nested EarthenBolt, RedShaman, BlueShaman and PurpleShaman
-- (Shaman.RedShaman, ...). debuff(enemy) is abstract: each colour defines it. Checked against the
-- compiled original by tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Shaman = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Shaman", Mob)

function Shaman:init()
	Mob.init(self)
	self.HT = 35
	self.HP = self.HT
	self._defenseSkill = 15

	self.EXP = 8
	self.maxLvl = 16

	self.loot = J.Generator.Category.WAND
	self._lootChance = f32(0.03) --initially, see lootChance()
end

function Shaman:damageRoll(): number
	return J.Random.NormalIntRange(5, 10)
end

function Shaman:attackSkill(_target: any): number
	return 18
end

function Shaman:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 6)
end

function Shaman:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Mob.canAttack(self, enemy)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
end

function Shaman:lootChance(): number
	--each drop makes future drops 1/3 as likely
	-- so loot chance looks like: 1/33, 1/100, 1/300, 1/900, etc.
	return f32(Mob.lootChance(self) * f32(f32(1 / 3) ^ J.Dungeon.LimitedDrops.SHAMAN_WAND.count))
end

function Shaman:createLoot(): any
	J.Dungeon.LimitedDrops.SHAMAN_WAND.count += 1
	return Mob.createLoot(self)
end

function Shaman:doAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	if
		J.Dungeon.level:adjacent(self.pos, enemy.pos)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos ~= enemy.pos
	then
		return Mob.doAttack(self, enemy)
	else
		if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
			self.sprite:zap(enemy.pos)
			return false
		else
			self:zap()
			return true
		end
	end
end

-- ---------- Shaman.EarthenBolt (public static) ----------

--used so resistances can differentiate between melee and magical attacks
local EarthenBolt = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Shaman$EarthenBolt")
Shaman.EarthenBolt = EarthenBolt

-- private void zap()
function Shaman:zap()
	local Dungeon = J.Dungeon
	local Random = J.Random
	self:spend(1)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	if J.Char.hit(self, enemy, true) then
		if Random.Int(2) == 0 then
			self:debuff(enemy)
			if enemy == Dungeon.hero then
				J.Sample.INSTANCE:play(J.Assets.Sounds.DEBUFF)
			end
		end

		local dmg = Random.NormalIntRange(6, 15)
		dmg = Jm.round(f32(dmg * J.AscensionChallenge.statModifier(self)))
		enemy:damage(dmg, Class.make(EarthenBolt))

		if not enemy:isAlive() and enemy == Dungeon.hero then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(self, "bolt_kill"))
		end
	else
		enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
	end
end

-- protected abstract void debuff(Char enemy)
function Shaman:debuff(_enemy: any)
	error("Shaman.debuff is abstract", 2)
end

function Shaman:onZapComplete()
	self:zap()
	self:next()
end

function Shaman:description(): string
	return Mob.description(self) .. "\n\n" .. J.Messages.get(self, "spell_desc")
end

-- ---------- Shaman.RedShaman, BlueShaman, PurpleShaman (public static) ----------

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Shaman$"

local RedShaman = Class.new(PREFIX .. "RedShaman", Shaman)
Shaman.RedShaman = RedShaman

function RedShaman:init()
	Shaman.init(self)
	self.spriteClass = J.ShamanSprite.Red
end

function RedShaman:debuff(enemy: any)
	local Weakness = J.Weakness
	J.Buff.prolong(enemy, Weakness, Weakness.DURATION)
end

local BlueShaman = Class.new(PREFIX .. "BlueShaman", Shaman)
Shaman.BlueShaman = BlueShaman

function BlueShaman:init()
	Shaman.init(self)
	self.spriteClass = J.ShamanSprite.Blue
end

function BlueShaman:debuff(enemy: any)
	local Vulnerable = J.Vulnerable
	J.Buff.prolong(enemy, Vulnerable, Vulnerable.DURATION)
end

local PurpleShaman = Class.new(PREFIX .. "PurpleShaman", Shaman)
Shaman.PurpleShaman = PurpleShaman

function PurpleShaman:init()
	Shaman.init(self)
	self.spriteClass = J.ShamanSprite.Purple
end

function PurpleShaman:debuff(enemy: any)
	local Hex = J.Hex
	J.Buff.prolong(enemy, Hex, Hex.DURATION)
end

function Shaman.random(): any
	local roll = J.Random.Float()
	if roll < f32(0.4) then
		return RedShaman
	elseif roll < f32(0.8) then
		return BlueShaman
	else
		return PurpleShaman
	end
end

return Shaman
