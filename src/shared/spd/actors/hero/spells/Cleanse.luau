-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Cleanse.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local ClericSpell = J.ClericSpell
local Cleanse = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Cleanse", ClericSpell)

Cleanse.INSTANCE = Class.make(Cleanse)

function Cleanse:icon(): number
	return J.HeroIcon.CLEANSE
end

function Cleanse:chargeUse(_hero: any): number
	return 2
end

function Cleanse:desc(): string
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local Talent = J.Talent
	local immunity = 2 * (Dungeon.hero:pointsInTalent(Talent.CLEANSE) - 1)
	if immunity > 0 then
		immunity += 1
	end
	local shield = 10 * Dungeon.hero:pointsInTalent(Talent.CLEANSE)
	return Messages.get(self, "desc", immunity, shield)
		.. "\n\n"
		.. Messages.get(self, "charge_cost", Jm.toInt(self:chargeUse(Dungeon.hero)))
end

function Cleanse:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.CLEANSE)
end

function Cleanse:onCast(tome: any, hero: any)
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local Talent = J.Talent
	local affected = Class.make(J.ArrayList)
	affected:add(hero)

	for _, mob in Dungeon.level.mobs:toArray() do
		if Dungeon.level.heroFOV[mob.pos] and mob.alignment == J.Char.Alignment.ALLY then
			affected:add(mob)
		end
	end

	local ally = J.PowerOfMany.getPoweredAlly()
	--hero is always affected, to just check for life linked ally
	if ally ~= nil and ally:buff(J.LifeLinkSpell.LifeLinkSpellBuff) ~= nil and not affected:contains(ally) then
		affected:add(ally)
	end

	for _, ch in affected do
		for _, b in ch:buffs() do
			if
				b.type == Buff.buffType.NEGATIVE
				and not Class.isA(b, J.AllyBuff)
				and not Class.isA(b, J.LostInventory)
			then
				b:detach()
			end
		end

		if hero:pointsInTalent(Talent.CLEANSE) > 1 then
			--0, 2, or 4. 1 less than displayed as spell is instant
			Buff.prolong(ch, J.PotionOfCleansing.Cleanse, 2 * (Dungeon.hero:pointsInTalent(Talent.CLEANSE) - 1))
		end
		Buff.affect(ch, J.Barrier):setShield(10 * hero:pointsInTalent(Talent.CLEANSE))
		Class.make(J.Flare, 6, 32):color(0xFF4CD2, true):show(ch.sprite, 2)
	end

	hero:spend(1)
	hero:busy()
	hero.sprite:operate(hero.pos)

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)

	self:onSpellCast(tome, hero)
end

return Cleanse
