-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/BlessSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedClericSpell = J.TargetedClericSpell
local BlessSpell =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.BlessSpell", TargetedClericSpell)

BlessSpell.INSTANCE = Class.make(BlessSpell)

function BlessSpell:icon(): number
	return J.HeroIcon.BLESS
end

function BlessSpell:targetingFlags(): number
	return -1 --auto-targeting behaviour is often wrong, so we don't use it
end

function BlessSpell:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.BLESS)
end

-- private void affectChar(Hero hero, Char ch)
local function affectChar(hero: any, ch: any)
	local Buff = J.Buff
	local Talent = J.Talent
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	Class.make(J.Flare, 6, 32):color(0xFFFF00, true):show(ch.sprite, 2)
	if ch == hero then
		Buff.prolong(ch, J.Bless, f32(2 + 4 * hero:pointsInTalent(Talent.BLESS)))
		Buff.affect(ch, J.Barrier):setShield(5 + 5 * hero:pointsInTalent(Talent.BLESS))
		ch.sprite:showStatusWithIcon(
			CharSprite.POSITIVE,
			tostring(5 + 5 * hero:pointsInTalent(Talent.BLESS)),
			FloatingText.SHIELDING
		)
	else
		Buff.prolong(ch, J.Bless, f32(5 + 5 * hero:pointsInTalent(Talent.BLESS)))
		local totalHeal = 5 + 5 * hero:pointsInTalent(Talent.BLESS)
		if ch.HT - ch.HP < totalHeal then
			local barrier = totalHeal - (ch.HT - ch.HP)
			barrier = math.max(barrier, 0)
			if ch.HP ~= ch.HT then
				ch.HP = ch.HT
				ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(totalHeal - barrier), FloatingText.HEALING)
			end
			if barrier > 0 then
				Buff.affect(ch, J.Barrier):setShield(barrier)
				ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(barrier), FloatingText.SHIELDING)
			end
		else
			ch.HP = ch.HP + totalHeal
			ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(totalHeal), FloatingText.HEALING)
		end
	end

	if ch.alignment ~= J.Char.Alignment.ALLY and hero.subClass == J.HeroSubClass.PRIEST then
		Buff.affect(ch, J.GuidingLight.Illuminated)
	end
end

function BlessSpell:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local ch = J.Actor.findChar(target)
	if ch == nil or not J.Dungeon.level.heroFOV[target] then
		J.GLog.w(J.Messages.get(self, "no_target"))
		return
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	affectChar(hero, ch)

	if ch == hero then
		hero:busy()
		hero.sprite:operate(ch.pos)
		hero:spend(1)
	else
		hero.sprite:zap(ch.pos)
		hero:spendAndNext(1)
	end

	local ally = J.PowerOfMany.getPoweredAlly()
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil then
		if ch == hero then
			affectChar(hero, ally) --if cast on hero, duplicate to ally
		elseif ally == ch then
			affectChar(hero, hero) --if cast on ally, duplicate to hero
		end
	end

	self:onSpellCast(tome, hero)
end

function BlessSpell:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local talentLvl = Dungeon.hero:pointsInTalent(J.Talent.BLESS)
	return Messages.get(self, "desc", 2 + 4 * talentLvl, 5 + 5 * talentLvl, 5 + 5 * talentLvl, 5 + 5 * talentLvl)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

return BlessSpell
