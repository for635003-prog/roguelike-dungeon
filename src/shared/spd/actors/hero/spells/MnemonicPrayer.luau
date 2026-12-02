-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/MnemonicPrayer.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The buff Corrosion is reached by its path.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TargetedClericSpell = J.TargetedClericSpell
local MnemonicPrayer =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.MnemonicPrayer", TargetedClericSpell)

MnemonicPrayer.INSTANCE = Class.make(MnemonicPrayer)

function MnemonicPrayer:icon(): number
	return J.HeroIcon.MNEMONIC_PRAYER
end

function MnemonicPrayer:targetingFlags(): number
	return J.Ballistica.STOP_TARGET
end

function MnemonicPrayer:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.MNEMONIC_PRAYER)
end

-- private void affectChar(Char ch, float extension); each buff class keeps its own branch, as in
-- the original
-- selene: allow(if_same_then_else)
local function affectChar(ch: any, extension: number)
	local Buff = J.Buff
	local Speck = J.Speck
	local Sample = J.Sample
	local isA = Class.isA
	if ch.alignment == J.Char.Alignment.ALLY then
		Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
		ch.sprite:emitter():start(Speck.factory(Speck.UP), 0.15, 4)

		for _, b in ch:buffs() do
			if b.type ~= Buff.buffType.POSITIVE or b.mnemonicExtended or b:icon() == J.BuffIndicator.NONE then
				continue
			end

			--does not boost buffs from armor abilities or T4 spells
			if
				isA(b, J.AscendedForm.AscendBuff)
				or isA(b, J.BodyForm.BodyFormBuff)
				or isA(b, J.SpiritForm.SpiritFormBuff)
				or isA(b, J.PowerOfMany.PowerBuff)
				or isA(b, J.BeamingRay.BeamingRayBoost)
				or isA(b, J.LifeLink)
				or isA(b, J.LifeLinkSpell.LifeLinkSpellBuff)
			then
				continue
			end

			--should consider some buffs that may be OP here, e.g. invuln
			if isA(b, J.FlavourBuff) then
				Buff.affect(ch, Class.of(b), extension)
			elseif isA(b, J.AdrenalineSurge) then
				b:delay(extension)
			elseif isA(b, J.ArcaneArmor) then
				b:delay(extension)
			elseif isA(b, J.ArtifactRecharge) then
				b:extend(extension)
			elseif isA(b, J.Barkskin) then
				b:delay(extension)
			elseif isA(b, J.FireImbue) then
				b:extend(extension)
			elseif isA(b, J.GreaterHaste) then
				b:extend(extension)
			elseif isA(b, J.Healing) then
				b:increaseHeal(Jm.toInt(extension))
			elseif isA(b, J.ToxicImbue) then
				b:extend(extension)
			elseif isA(b, J.WellFed) then
				b:extend(extension)
			elseif isA(b, J.ElixirOfAquaticRejuvenation.AquaHealing) then
				b:extend(extension)
			elseif isA(b, J.ScrollOfChallenge.ChallengeArena) then
				b:extend(extension)
			elseif isA(b, J.ShieldBuff) then
				b:delay(extension)
			elseif isA(b, J.Kinetic.ConservedDamage) then
				b:delay(extension)
			elseif isA(b, J.Sungrass.Health) then
				b:boost(Jm.toInt(extension))
			end
			b.mnemonicExtended = true
		end
	else
		Sample.INSTANCE:play(J.Assets.Sounds.DEBUFF)
		ch.sprite:emitter():start(Speck.factory(Speck.DOWN), 0.15, 4)
		Buff.affect(ch, J.GuidingLight.Illuminated)

		for _, b in ch:buffs() do
			if b.type ~= Buff.buffType.NEGATIVE or b.mnemonicExtended then
				continue
			end

			--this might need a nerf of aggression vs bosses. (perhaps nerf the extension?)
			if isA(b, J.FlavourBuff) then
				Buff.affect(ch, Class.of(b), extension)
			elseif isA(b, J.Bleeding) then
				b:extend(extension)
			elseif isA(b, J.Burning) then
				b:extend(extension)
			elseif isA(b, J.get("spd/actors/buffs/Corrosion")) then
				b:extend(extension)
			elseif isA(b, J.Dread) then
				b:extend(extension)
			elseif isA(b, J.Ooze) then
				b:extend(extension)
			elseif isA(b, J.Poison) then
				b:extend(extension)
			elseif isA(b, J.Viscosity.DeferedDamage) then
				b:extend(extension)
			end
			b.mnemonicExtended = true
		end
	end
end

function MnemonicPrayer:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local ch = J.Actor.findChar(target)
	if ch == nil or not J.Dungeon.level.heroFOV[target] then
		J.GLog.w(J.Messages.get(self, "no_target"))
		return
	end

	J.QuickSlotButton.target(ch)

	local extension = 2 + hero:pointsInTalent(J.Talent.MNEMONIC_PRAYER)

	affectChar(ch, extension)

	local ally = J.PowerOfMany.getPoweredAlly()
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
		if ch == hero then
			affectChar(ally, extension) --if cast on hero, duplicate to ally
		elseif ch == ally then
			affectChar(hero, extension) --if cast on ally, duplicate to hero
		end
	end

	if ch == hero then
		hero.sprite:operate(ch.pos)
		J.BuffIndicator.refreshHero()
	else
		hero.sprite:zap(ch.pos)
		hero:next()
	end

	self:onSpellCast(tome, hero)
end

function MnemonicPrayer:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	return Messages.get(self, "desc", 2 + Dungeon.hero:pointsInTalent(J.Talent.MNEMONIC_PRAYER))
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

return MnemonicPrayer
