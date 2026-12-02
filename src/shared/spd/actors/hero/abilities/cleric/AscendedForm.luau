-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/abilities/cleric/AscendedForm.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ArmorAbility = J.ArmorAbility
local AscendedForm =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.AscendedForm", ArmorAbility)

local ShieldBuff = J.ShieldBuff
local AscendBuff = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.actors.hero.abilities.cleric.AscendedForm$AscendBuff",
	ShieldBuff
)
AscendedForm.AscendBuff = AscendBuff

function AscendedForm:init()
	ArmorAbility.init(self)
	self.baseChargeUse = 50
end

function AscendedForm:activate(armor: any, hero: any, _target: number?)
	J.Buff.affect(hero, AscendBuff):reset()
	hero.sprite:operate(hero.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
	Class.make(J.Flare, 6, 48):color(0xFFFF00, true):show(hero.sprite, 2)

	armor.charge = f32(armor.charge - self:chargeUse(hero))
	armor:updateQuickslot()
	J.Invisibility.dispel()
	hero:spendAndNext(J.Actor.TICK)
end

function AscendedForm:icon(): number
	return J.HeroIcon.ASCENDED_FORM
end

function AscendedForm:talents(): any
	local Talent = J.Talent
	return J.JArray.of(Talent.DIVINE_INTERVENTION, Talent.JUDGEMENT, Talent.FLASH, Talent.HEROIC_ENERGY)
end

-- ---------- AscendBuff ----------

AscendBuff.DURATION = 10

function AscendBuff:init()
	ShieldBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.detachesAtZero = false
	self.shieldUsePriority = 1

	self.left = 10
	self.spellCasts = 0
	self.flashCasts = 0
	self.divineInverventionCast = false
end

function AscendBuff:icon(): number
	return J.BuffIndicator.ASCEND
end

function AscendBuff:iconFadePercent(): number
	return math.max(0, f32(f32(AscendBuff.DURATION - self.left) / AscendBuff.DURATION))
end

function AscendBuff:iconTextDisplay(): string
	return tostring(Jm.toInt(self.left))
end

function AscendBuff:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.GLOWING)
	else
		self.target.sprite:remove(State.GLOWING)
	end
end

function AscendBuff:reset()
	self:setShield(30)
	self.left = Jm.toInt(AscendBuff.DURATION)
end

function AscendBuff:extend(amt: number)
	self.left += amt
end

function AscendBuff:act(): boolean
	self.left -= 1
	if self.left <= 0 then
		self:detach()
		local DivineShield = J.DivineIntervention.DivineShield
		for _, ch in J.Actor.chars() do
			if ch:buff(DivineShield) ~= nil then
				ch:buff(DivineShield):detach()
			end
		end
		return true
	end

	self:spend(J.Actor.TICK)
	return true
end

function AscendBuff:desc(): string
	return J.Messages.get(self, "desc", self:shielding(), self.left)
end

AscendBuff.LEFT = "left"
AscendBuff.SPELL_CASTS = "spell_casts"
AscendBuff.FLASH_CASTS = "flash_casts"
AscendBuff.DIVINE_INTERVENTION_CAST = "divine_intervention_cast"

function AscendBuff:storeInBundle(bundle: any)
	ShieldBuff.storeInBundle(self, bundle)
	bundle:put(AscendBuff.LEFT, self.left)
	bundle:put(AscendBuff.SPELL_CASTS, self.spellCasts)
	bundle:put(AscendBuff.FLASH_CASTS, self.flashCasts)
	bundle:put(AscendBuff.DIVINE_INTERVENTION_CAST, self.divineInverventionCast)
end

function AscendBuff:restoreFromBundle(bundle: any)
	ShieldBuff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(AscendBuff.LEFT)
	self.spellCasts = bundle:getInt(AscendBuff.SPELL_CASTS)
	self.flashCasts = bundle:getInt(AscendBuff.FLASH_CASTS)
	self.divineInverventionCast = bundle:getBoolean(AscendBuff.DIVINE_INTERVENTION_CAST)
end

return AscendedForm
