-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Flash.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TargetedClericSpell = J.TargetedClericSpell
local Flash = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Flash", TargetedClericSpell)

Flash.INSTANCE = Class.make(Flash)

function Flash:icon(): number
	return J.HeroIcon.FLASH
end

function Flash:chargeUse(hero: any): number
	local AscendBuff = J.AscendedForm.AscendBuff
	if hero:buff(AscendBuff) ~= nil then
		return 2 + hero:buff(AscendBuff).flashCasts
	else
		return 2
	end
end

function Flash:canCast(hero: any): boolean
	return TargetedClericSpell.canCast(self, hero)
		and hero:hasTalent(J.Talent.FLASH)
		and hero:buff(J.AscendedForm.AscendBuff) ~= nil
end

function Flash:targetingFlags(): number
	return -1 --targets an empty cell, not an enemy
end

function Flash:onTargetSelected(tome: any, hero: any, target: number?)
	if target == nil then
		return
	end

	local level = J.Dungeon.level
	if
		level.solid[target]
		or (not level.mapped[target] and not level.visited[target])
		or level:distance(hero.pos, target) > 2 + hero:pointsInTalent(J.Talent.FLASH)
	then
		J.GLog.w(J.Messages.get(self, "invalid_target"))
		return
	end

	if J.ScrollOfTeleportation.teleportToLocation(hero, target) then
		hero:spendAndNext(1)
		self:onSpellCast(tome, hero)
		hero:buff(J.AscendedForm.AscendBuff).flashCasts += 1
	end
end

return Flash
