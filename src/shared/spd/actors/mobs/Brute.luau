-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Brute.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested BruteRage (Brute.BruteRage, a ShieldBuff). Checked against the
-- compiled original by tests/spec/caves_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local ShieldBuff = J.ShieldBuff
local Brute = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Brute", Mob)

function Brute:init()
	Mob.init(self)
	self.spriteClass = J.BruteSprite

	self.HT = 40
	self.HP = self.HT
	self._defenseSkill = 15

	self.EXP = 8
	self.maxLvl = 16

	self.loot = J.Gold
	self._lootChance = f32(0.5)

	self.hasRaged = false

	--cache this buff to prevent having to call buff(...) a bunch in isAlive
	self.rage = nil
end

function Brute:damageRoll(): number
	local Random = J.Random
	return if self:buff(Brute.BruteRage) ~= nil then Random.NormalIntRange(15, 40) else Random.NormalIntRange(5, 25)
end

function Brute:attackSkill(_target: any): number
	return 20
end

function Brute:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 8)
end

function Brute:die(cause: any)
	Mob.die(self, cause)

	if cause == J.Chasm then
		self.hasRaged = true --don't let enrage trigger for chasm deaths
	end
end

function Brute:isAlive(): boolean
	if Mob.isAlive(self) then
		return true
	else
		if not self.hasRaged then
			self:triggerEnrage()
		end
		if self.rage == nil then
			for _, b in self:buffs(Brute.BruteRage) do
				self.rage = b
			end
		end
		return self.rage ~= nil and self.rage:shielding() > 0
	end
end

function Brute:triggerEnrage()
	self.rage = J.Buff.affect(self, Brute.BruteRage)
	self.rage:setShield(self.HT // 2 + 4)
	self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(self.HT // 2), J.FloatingText.SHIELDING)
	if J.Dungeon.level.heroFOV[self.pos] then
		J.SpellSprite.show(self, J.SpellSprite.BERSERK)
	end
	self:spend(J.Actor.TICK)
	self.hasRaged = true
end

local HAS_RAGED = "has_raged"

function Brute:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(HAS_RAGED, self.hasRaged)
end

function Brute:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.hasRaged = bundle:getBoolean(HAS_RAGED)
end

-- ---------- Brute.BruteRage (public static, a ShieldBuff) ----------

local BruteRage = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Brute$BruteRage", ShieldBuff)
Brute.BruteRage = BruteRage

function BruteRage:init()
	ShieldBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function BruteRage:act(): boolean
	if self.target.HP > 0 then
		self:detach()
		return true
	end

	self:absorbDamage(Jm.round(f32(4 * J.AscensionChallenge.statModifier(self.target))))

	if self:shielding() <= 0 then
		self.target:die(nil)
	end

	self:spend(J.Actor.TICK)

	return true
end

function BruteRage:detach()
	ShieldBuff.detach(self)
	self:decShield(self:shielding()) --clear shielding to track that this was detached
end

function BruteRage:icon(): number
	return J.BuffIndicator.FURY
end

function BruteRage:desc(): string
	return J.Messages.get(self, "desc", self:shielding())
end

return Brute
