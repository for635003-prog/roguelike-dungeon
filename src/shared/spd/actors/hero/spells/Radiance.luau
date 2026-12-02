-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/Radiance.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ClericSpell = J.ClericSpell
local Radiance = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.Radiance", ClericSpell)

Radiance.INSTANCE = Class.make(Radiance)

function Radiance:icon(): number
	return J.HeroIcon.RADIANCE
end

function Radiance:chargeUse(_hero: any): number
	return 2
end

function Radiance:canCast(hero: any): boolean
	return ClericSpell.canCast(self, hero) and hero.subClass == J.HeroSubClass.PRIEST
end

function Radiance:onCast(tome: any, hero: any)
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local GuidingLight = J.GuidingLight

	J.GameScene.flash(0x80FFFFFF)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)

	if Dungeon.level.viewDistance < 6 then
		Buff.prolong(hero, J.Light, if Dungeon.isChallenged(J.Challenges.DARKNESS) then 20 else 100)
	end

	for _, mob in Dungeon.level.mobs:toArray() do
		if mob.alignment ~= J.Char.Alignment.ALLY and Dungeon.level.heroFOV[mob.pos] then
			if mob:buff(GuidingLight.Illuminated) ~= nil then
				mob:damage(hero.lvl + 5, GuidingLight.INSTANCE)
			else
				Buff.affect(mob, GuidingLight.Illuminated)
				Buff.affect(mob, GuidingLight.WasIlluminatedTracker)
			end
			if mob:isActive() then
				Buff.affect(mob, J.Paralysis, 3)
			end
		end
	end

	hero:spend(1)
	hero:busy()
	hero.sprite:operate(hero.pos)

	self:onSpellCast(tome, hero)
end

return Radiance
