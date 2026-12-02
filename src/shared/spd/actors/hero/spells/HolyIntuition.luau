-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/HolyIntuition.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryClericSpell = J.InventoryClericSpell
local HolyIntuition =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.HolyIntuition", InventoryClericSpell)

HolyIntuition.INSTANCE = Class.make(HolyIntuition)

function HolyIntuition:icon(): number
	return J.HeroIcon.HOLY_INTUITION
end

function HolyIntuition:usableOnItem(item: any): boolean
	return (Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand))
		and not item:isIdentified()
		and not item.cursedKnown
end

function HolyIntuition:chargeUse(hero: any): number
	return 4 - hero:pointsInTalent(J.Talent.HOLY_INTUITION)
end

function HolyIntuition:canCast(hero: any): boolean
	return InventoryClericSpell.canCast(self, hero) and hero:hasTalent(J.Talent.HOLY_INTUITION)
end

function HolyIntuition:onItemSelected(tome: any, hero: any, item: any)
	if item == nil then
		return
	end

	item.cursedKnown = true

	if item.cursed then
		J.GLog.w(J.Messages.get(self, "cursed"))
	else
		J.GLog.i(J.Messages.get(self, "uncursed"))
	end

	hero:spend(1)
	hero:busy()
	hero.sprite:operate(hero.pos)
	hero.sprite.parent:add(Class.make(J.Identification, hero.sprite:center():offset(0, -16)))

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	self:onSpellCast(tome, hero)
end

return HolyIntuition
