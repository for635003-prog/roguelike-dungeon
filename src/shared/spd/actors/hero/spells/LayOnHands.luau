-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/LayOnHands.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TargetedClericSpell = J.TargetedClericSpell
local LayOnHands =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.LayOnHands", TargetedClericSpell)

LayOnHands.INSTANCE = Class.make(LayOnHands)

function LayOnHands:icon(): number
	return J.HeroIcon.LAY_ON_HANDS
end

function LayOnHands:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	return Messages.get(self, "desc", 10 + 5 * Dungeon.hero:pointsInTalent(J.Talent.LAY_ON_HANDS))
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function LayOnHands:targetingFlags(): number
	return -1 --auto-targeting behaviour is often wrong, so we don't use it
end

function LayOnHands:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.LAY_ON_HANDS)
end

-- private void affectChar(Hero hero, Char ch)
local function affectChar(hero: any, ch: any)
	local Buff = J.Buff
	local Barrier = J.Barrier
	local CharSprite = J.CharSprite
	local FloatingText = J.FloatingText
	local totalHeal = 10 + 5 * hero:pointsInTalent(J.Talent.LAY_ON_HANDS)
	local totalBarrier = 0
	if ch == hero then
		local barrier = Buff.affect(ch, Barrier)
		totalBarrier = totalHeal
		totalBarrier = math.min(3 * totalHeal - barrier:shielding(), totalBarrier)
		totalBarrier = math.max(0, totalBarrier)
		Buff.affect(ch, Barrier):incShield(totalBarrier)
		ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(totalBarrier), FloatingText.SHIELDING)
	else
		if ch.HT - ch.HP < totalHeal then
			totalBarrier = totalHeal - (ch.HT - ch.HP)
			if ch.HP ~= ch.HT then
				ch.HP = ch.HT
				ch.sprite:showStatusWithIcon(
					CharSprite.POSITIVE,
					tostring(totalHeal - totalBarrier),
					FloatingText.HEALING
				)
			end
			if totalBarrier > 0 then
				local barrier = Buff.affect(ch, Barrier)
				totalBarrier = math.min(3 * totalHeal - barrier:shielding(), totalBarrier)
				totalBarrier = math.max(0, totalBarrier)
				if totalBarrier > 0 then
					barrier:incShield(totalBarrier)
					ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(totalBarrier), FloatingText.SHIELDING)
				end
			end
		else
			ch.HP = ch.HP + totalHeal
			ch.sprite:showStatusWithIcon(CharSprite.POSITIVE, tostring(totalHeal), FloatingText.HEALING)
		end
	end
end

function LayOnHands:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	if J.Dungeon.level:distance(hero.pos, target) > 1 then
		J.GLog.w(J.Messages.get(self, "invalid_target"))
		return
	end

	local ch = J.Actor.findChar(target)
	if ch == nil then
		J.GLog.w(J.Messages.get(self, "no_target"))
		return
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)

	affectChar(hero, ch)

	if ch == hero then
		hero.sprite:operate(ch.pos)
		hero:next()
	else
		hero.sprite:zap(ch.pos)
		hero:next()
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

return LayOnHands
