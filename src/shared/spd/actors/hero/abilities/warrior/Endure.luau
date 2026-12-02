-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/warrior/Endure.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- EndureTracker's damageBonus is a Java int that compound assignments with floats truncate:
-- `damageBonus += damage/2` is toInt(damageBonus + damage/2) in float arithmetic.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local Endure = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.Endure", ArmorAbility)

local FlavourBuff = J.FlavourBuff
local EndureTracker = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.warrior.Endure$EndureTracker",
	FlavourBuff
)
Endure.EndureTracker = EndureTracker

function Endure:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 50
end

function Endure:activate(armor: any, hero: any, _target: number?)
	local Buff = J.Buff
	if hero:buff(EndureTracker) ~= nil then
		hero:buff(EndureTracker):detach()
	end
	Buff.prolong(hero, EndureTracker, 12)

	local combo = hero:buff(J.Combo)
	if combo ~= nil then
		combo:addTime(3)
	end
	hero.sprite:operate(hero.pos)

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	J.Item.updateQuickslot()
	J.Invisibility.dispel()
	hero:spendAndNext(3)
end

-- ---------- EndureTracker ----------

function EndureTracker:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.enduring = true

	self.damageBonus = 0
	self.hitsLeft = 0
end

function EndureTracker:icon(): number
	local BuffIndicator = J.BuffIndicator
	return if self.enduring then BuffIndicator.NONE else BuffIndicator.ARMOR
end

function EndureTracker:tintIcon(icon: any)
	icon:hardlight(1, 0, 0)
end

function EndureTracker:iconFadePercent(): number
	return math.max(0, f32(f32(10 - self:visualcooldown()) / 10))
end

function EndureTracker:desc(): string
	return J.Messages.get(self, "desc", self.damageBonus, self.hitsLeft)
end

function EndureTracker:adjustDamageTaken(damage: number): number
	if self.enduring then
		self.damageBonus = Jm.toInt(f32(self.damageBonus + f32(damage / 2)))

		local damageMulti = f32(0.5)
		local Dungeon = J.Dungeon
		local Talent = J.Talent
		if Dungeon.hero:hasTalent(Talent.SHRUG_IT_OFF) then
			--total damage reduction is 60%/68%/74%/80%, based on points in talent
			damageMulti = f32(damageMulti * f32(0.8) ^ Dungeon.hero:pointsInTalent(Talent.SHRUG_IT_OFF))
		end

		return f32(damage * damageMulti)
	end
	return damage
end

function EndureTracker:endEnduring()
	if not self.enduring then
		return
	end

	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Char = J.Char

	self.enduring = false
	self.damageBonus = Jm.toInt(
		f32(self.damageBonus * f32(1 + f32(f32(0.15) * Dungeon.hero:pointsInTalent(Talent.SUSTAINED_RETRIBUTION))))
	)

	local nearby = 0
	for _, ch in J.Actor.chars() do
		if ch.alignment == Char.Alignment.ENEMY and Dungeon.level:distance(self.target.pos, ch.pos) <= 2 then
			nearby += 1
		end
	end
	self.damageBonus = Jm.toInt(
		f32(
			self.damageBonus * f32(1 + f32(f32(nearby * f32(0.05)) * Dungeon.hero:pointsInTalent(Talent.EVEN_THE_ODDS)))
		)
	)

	self.hitsLeft = 1 + Dungeon.hero:pointsInTalent(Talent.SUSTAINED_RETRIBUTION)
	self.damageBonus = Jm.idiv(self.damageBonus, self.hitsLeft)

	if self.damageBonus > 0 then
		self.target.sprite:centerEmitter():start(J.Speck.factory(J.Speck.SCREAM), 0.3, 3)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)
		J.SpellSprite.show(self.target, J.SpellSprite.BERSERK)
	else
		self:detach()
	end
end

function EndureTracker:damageFactor(damage: number): number
	if self.enduring then
		return damage
	else
		local bonusDamage = self.damageBonus
		self.hitsLeft -= 1

		if self.hitsLeft <= 0 then
			self:detach()
		end
		return f32(damage + bonusDamage)
	end
end

EndureTracker.ENDURING = "enduring"
EndureTracker.DAMAGE_BONUS = "damage_bonus"
EndureTracker.HITS_LEFT = "hits_left"

function EndureTracker:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(EndureTracker.ENDURING, self.enduring)
	bundle:put(EndureTracker.DAMAGE_BONUS, self.damageBonus)
	bundle:put(EndureTracker.HITS_LEFT, self.hitsLeft)
end

function EndureTracker:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.enduring = bundle:getBoolean(EndureTracker.ENDURING)
	self.damageBonus = bundle:getInt(EndureTracker.DAMAGE_BONUS)
	self.hitsLeft = bundle:getInt(EndureTracker.HITS_LEFT)
end

function Endure:icon(): number
	return J.HeroIcon.ENDURE
end

function Endure:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.SUSTAINED_RETRIBUTION, Talent.SHRUG_IT_OFF, Talent.EVEN_THE_ODDS, Talent.HEROIC_ENERGY)
end

return Endure
