-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/ClericSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An abstract class: onCast(tome, hero) is given by each spell.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.ClericSpell")

function ClericSpell:init() end

function ClericSpell:onCast(_tome: any, _hero: any)
	error("ClericSpell.onCast is abstract", 2)
end

function ClericSpell:chargeUse(_hero: any): number
	return 1
end

function ClericSpell:canCast(_hero: any): boolean
	return true
end

function ClericSpell:name(): string
	return J.Messages.get(self, "name")
end

function ClericSpell:shortDesc(): string
	local Messages = J.Messages
	return Messages.get(self, "short_desc")
		.. " "
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(J.Dungeon.hero)))
end

function ClericSpell:desc(): string
	local Messages = J.Messages
	return Messages.get(self, "desc")
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(J.Dungeon.hero)))
end

function ClericSpell:usesTargeting(): boolean
	return false
end

function ClericSpell:targetingFlags(): number
	return -1 -- -1 for no targeting
end

function ClericSpell:icon(): number
	return J.HeroIcon.NONE
end

function ClericSpell:onSpellCast(tome: any, hero: any)
	local Talent = J.Talent
	local Buff = J.Buff
	J.Invisibility.dispel()
	if hero:hasTalent(Talent.SATIATED_SPELLS) and hero:buff(Talent.SatiatedSpellsTracker) ~= nil then
		local amount = 1 + 2 * hero:pointsInTalent(Talent.SATIATED_SPELLS)
		Buff.affect(hero, J.Barrier):setShield(amount)
		local ally = J.PowerOfMany.getPoweredAlly()
		if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
			Buff.affect(ally, J.Barrier):setShield(amount)
		end
		hero:buff(Talent.SatiatedSpellsTracker):detach()
	end
	tome:spendCharge(self:chargeUse(hero))
	Talent.onArtifactUsed(hero)
	if hero.subClass == J.HeroSubClass.PALADIN then
		local HolyWeapon = J.HolyWeapon
		local HolyWard = J.HolyWard
		if self ~= HolyWeapon.INSTANCE and hero:buff(HolyWeapon.HolyWepBuff) ~= nil then
			hero:buff(HolyWeapon.HolyWepBuff):extend(f32(10 * self:chargeUse(hero)))
		end
		if self ~= HolyWard.INSTANCE and hero:buff(HolyWard.HolyArmBuff) ~= nil then
			hero:buff(HolyWard.HolyArmBuff):extend(f32(10 * self:chargeUse(hero)))
		end
	end

	local AscendBuff = J.AscendedForm.AscendBuff
	if hero:buff(AscendBuff) ~= nil then
		hero:buff(AscendBuff).spellCasts += 1
		hero:buff(AscendBuff):incShield(Jm.toInt(f32(10 * self:chargeUse(hero))))
	end
end

function ClericSpell.getSpellList(cleric: any, tier: number): any
	local Talent = J.Talent
	local HeroSubClass = J.HeroSubClass
	local spells = Class.make(J.ArrayList)

	if tier == 1 then
		spells:add(J.GuidingLight.INSTANCE)
		spells:add(J.HolyWeapon.INSTANCE)
		spells:add(J.HolyWard.INSTANCE)

		if cleric:hasTalent(Talent.HOLY_INTUITION) then
			spells:add(J.HolyIntuition.INSTANCE)
		end

		if cleric:hasTalent(Talent.SHIELD_OF_LIGHT) then
			spells:add(J.ShieldOfLight.INSTANCE)
		end
	elseif tier == 2 then
		if cleric:hasTalent(Talent.RECALL_INSCRIPTION) then
			spells:add(J.RecallInscription.INSTANCE)
		end

		if cleric:hasTalent(Talent.SUNRAY) then
			spells:add(J.Sunray.INSTANCE)
		end

		if cleric:hasTalent(Talent.DIVINE_SENSE) then
			spells:add(J.DivineSense.INSTANCE)
		end

		if cleric:hasTalent(Talent.BLESS) then
			spells:add(J.BlessSpell.INSTANCE)
		end
	elseif tier == 3 then
		if cleric.subClass == HeroSubClass.PRIEST then
			spells:add(J.Radiance.INSTANCE)
		elseif cleric.subClass == HeroSubClass.PALADIN then
			spells:add(J.Smite.INSTANCE)
		end

		if cleric:hasTalent(Talent.CLEANSE) then
			spells:add(J.Cleanse.INSTANCE)
		end

		if cleric:hasTalent(Talent.HOLY_LANCE) then
			spells:add(J.HolyLance.INSTANCE)
		end
		if cleric:hasTalent(Talent.HALLOWED_GROUND) then
			spells:add(J.HallowedGround.INSTANCE)
		end
		if cleric:hasTalent(Talent.MNEMONIC_PRAYER) then
			spells:add(J.MnemonicPrayer.INSTANCE)
		end

		if cleric:hasTalent(Talent.LAY_ON_HANDS) then
			spells:add(J.LayOnHands.INSTANCE)
		end
		if cleric:hasTalent(Talent.AURA_OF_PROTECTION) then
			spells:add(J.AuraOfProtection.INSTANCE)
		end
		if cleric:hasTalent(Talent.WALL_OF_LIGHT) then
			spells:add(J.WallOfLight.INSTANCE)
		end
	elseif tier == 4 then
		if cleric:hasTalent(Talent.DIVINE_INTERVENTION) then
			spells:add(J.DivineIntervention.INSTANCE)
		end
		if cleric:hasTalent(Talent.JUDGEMENT) then
			spells:add(J.Judgement.INSTANCE)
		end
		if cleric:hasTalent(Talent.FLASH) then
			spells:add(J.Flash.INSTANCE)
		end

		if cleric:hasTalent(Talent.BODY_FORM) then
			spells:add(J.BodyForm.INSTANCE)
		end
		if cleric:hasTalent(Talent.MIND_FORM) then
			spells:add(J.MindForm.INSTANCE)
		end
		if cleric:hasTalent(Talent.SPIRIT_FORM) then
			spells:add(J.SpiritForm.INSTANCE)
		end

		if cleric:hasTalent(Talent.BEAMING_RAY) then
			spells:add(J.BeamingRay.INSTANCE)
		end
		if cleric:hasTalent(Talent.LIFE_LINK) then
			spells:add(J.LifeLinkSpell.INSTANCE)
		end
		if cleric:hasTalent(Talent.STASIS) then
			spells:add(J.Stasis.INSTANCE)
		end
	end

	return spells
end

function ClericSpell.getAllSpells(): any
	local spells = Class.make(J.ArrayList)
	spells:add(J.GuidingLight.INSTANCE)
	spells:add(J.HolyWeapon.INSTANCE)
	spells:add(J.HolyWard.INSTANCE)
	spells:add(J.HolyIntuition.INSTANCE)
	spells:add(J.ShieldOfLight.INSTANCE)
	spells:add(J.RecallInscription.INSTANCE)
	spells:add(J.Sunray.INSTANCE)
	spells:add(J.DivineSense.INSTANCE)
	spells:add(J.BlessSpell.INSTANCE)
	spells:add(J.Cleanse.INSTANCE)
	spells:add(J.Radiance.INSTANCE)
	spells:add(J.Smite.INSTANCE)
	spells:add(J.LayOnHands.INSTANCE)
	spells:add(J.AuraOfProtection.INSTANCE)
	spells:add(J.WallOfLight.INSTANCE)
	spells:add(J.HolyLance.INSTANCE)
	spells:add(J.HallowedGround.INSTANCE)
	spells:add(J.MnemonicPrayer.INSTANCE)
	spells:add(J.DivineIntervention.INSTANCE)
	spells:add(J.Judgement.INSTANCE)
	spells:add(J.Flash.INSTANCE)
	spells:add(J.BodyForm.INSTANCE)
	spells:add(J.MindForm.INSTANCE)
	spells:add(J.SpiritForm.INSTANCE)
	spells:add(J.BeamingRay.INSTANCE)
	spells:add(J.LifeLinkSpell.INSTANCE)
	spells:add(J.Stasis.INSTANCE)
	return spells
end

return ClericSpell
