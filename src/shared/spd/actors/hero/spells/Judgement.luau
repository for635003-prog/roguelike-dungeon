-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Judgement.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ClericSpell = J.ClericSpell
local Judgement = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Judgement", ClericSpell)

Judgement.INSTANCE = Class.make(Judgement)

function Judgement:icon(): number
	return J.HeroIcon.JUDGEMENT
end

function Judgement:chargeUse(_hero: any): number
	return 3
end

function Judgement:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.JUDGEMENT)
		and hero:buff(J.AscendedForm.AscendBuff) ~= nil
end

-- Math.round(damageBase*spellCasts/3f)
local function castsBonus(damageBase: number, spellCasts: number): number
	return Jm.round(f32((damageBase * spellCasts) / 3))
end

function Judgement:onCast(tome: any, hero: any)
	hero.sprite:attack(hero.pos, function()
		local Dungeon = J.Dungeon
		local AscendBuff = J.AscendedForm.AscendBuff
		J.GameScene.flash(0x80FFFFFF)
		J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)

		local damageBase = 5 + 5 * hero:pointsInTalent(J.Talent.JUDGEMENT)
		damageBase += castsBonus(damageBase, hero:buff(AscendBuff).spellCasts)

		for _, ch in J.Actor.chars() do
			if ch.alignment ~= hero.alignment and Dungeon.level.heroFOV[ch.pos] then
				ch:damage(J.Hero.heroDamageIntRange(damageBase, 2 * damageBase), self)
				if hero.subClass == J.HeroSubClass.PRIEST then
					J.Buff.affect(ch, J.GuidingLight.Illuminated)
				end
			end
		end

		hero:spendAndNext(1)
		self:onSpellCast(tome, hero)
		hero:buff(AscendBuff).spellCasts = 0
	end)
	hero:busy()
end

function Judgement:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local AscendBuff = J.AscendedForm.AscendBuff
	local baseDmg = 5 + 5 * Dungeon.hero:pointsInTalent(J.Talent.JUDGEMENT)
	local totalBaseDmg = baseDmg
	if Dungeon.hero:buff(AscendBuff) ~= nil then
		totalBaseDmg += castsBonus(baseDmg, Dungeon.hero:buff(AscendBuff).spellCasts)
	end

	return Messages.get(self, "desc", baseDmg, 2 * baseDmg, totalBaseDmg, 2 * totalBaseDmg)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

return Judgement
