-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/DivineIntervention.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local ClericSpell = J.ClericSpell
local DivineIntervention =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.DivineIntervention", ClericSpell)

local ShieldBuff = J.ShieldBuff
local DivineShield =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.DivineIntervention$DivineShield", ShieldBuff)
DivineIntervention.DivineShield = DivineShield

DivineIntervention.INSTANCE = Class.make(DivineIntervention)

function DivineIntervention:icon(): number
	return J.HeroIcon.DIVINE_INTERVENTION
end

function DivineIntervention:chargeUse(_hero: any): number
	return 5
end

function DivineIntervention:canCast(hero: any): boolean
	local AscendBuff = J.AscendedForm.AscendBuff
	return ClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.DIVINE_INTERVENTION)
		and hero:buff(AscendBuff) ~= nil
		and not hero:buff(AscendBuff).divineInverventionCast
end

function DivineIntervention:onCast(tome: any, hero: any)
	local Talent = J.Talent
	local AscendBuff = J.AscendedForm.AscendBuff
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP, 1, 1.2)
	hero.sprite:operate(hero.pos)

	for _, ch in J.Actor.chars() do
		if ch.alignment == J.Char.Alignment.ALLY and ch ~= hero then
			J.Buff.affect(ch, DivineShield):setShield(100 + 50 * hero:pointsInTalent(Talent.DIVINE_INTERVENTION))
			Class.make(J.Flare, 6, 32):color(0xFFFF00, true):show(ch.sprite, 2)
		end
	end

	hero:spendAndNext(1)
	self:onSpellCast(tome, hero)

	--we apply buffs here so that the 5 charge cost and shield boost do not stack
	hero:buff(AscendBuff):setShield(100 + 50 * hero:pointsInTalent(Talent.DIVINE_INTERVENTION))
	Class.make(J.Flare, 6, 32):color(0xFFFF00, true):show(hero.sprite, 2)

	hero:buff(AscendBuff).divineInverventionCast = true
	hero:buff(AscendBuff):extend(2 + hero:pointsInTalent(Talent.DIVINE_INTERVENTION))
end

function DivineIntervention:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local points = Dungeon.hero:pointsInTalent(J.Talent.DIVINE_INTERVENTION)
	local shield = 100 + 50 * points
	local leftBonus = 2 + points
	return Messages.get(self, "desc", shield, leftBonus)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

-- ---------- DivineShield ----------

function DivineShield:init()
	ShieldBuff.init(self)
	self.shieldUsePriority = 1
end

function DivineShield:act(): boolean
	local Dungeon = J.Dungeon
	if Dungeon.hero == nil or Dungeon.hero:buff(J.AscendedForm.AscendBuff) == nil then
		self:detach()
	end
	self:spend(J.Actor.TICK)
	return true
end

function DivineShield:shielding(): number
	local Dungeon = J.Dungeon
	if Dungeon.hero == nil or Dungeon.hero:buff(J.AscendedForm.AscendBuff) == nil then
		return 0
	end
	return ShieldBuff.shielding(self)
end

function DivineShield:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.SHIELDED)
	else
		self.target.sprite:remove(State.SHIELDED)
	end
end

return DivineIntervention
