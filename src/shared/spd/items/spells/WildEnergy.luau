-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/WildEnergy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedSpell = J.TargetedSpell
local WildEnergy = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.WildEnergy", TargetedSpell)

local OUT_QUANTITY = 5

function WildEnergy:init()
	TargetedSpell.init(self)
	self._image = J.ItemSpriteSheet.WILD_ENERGY
	self.usesTargeting = true
	self.talentChance = f32(1 / OUT_QUANTITY)
end

--we rely on cursedWand to do fx instead
function WildEnergy:fx(bolt: any, callback: () -> ())
	J.CursedWand.cursedZap(self, J.Item.curUser, bolt, callback)
end

function WildEnergy:affectTarget(_bolt: any, hero: any)
	J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
	J.ScrollOfRecharging.charge(hero)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.CHARGE)

	hero.belongings:charge(1)
	local ArtifactRecharge = J.ArtifactRecharge
	ArtifactRecharge.chargeArtifacts(hero, 4)

	J.Buff.affect(hero, J.Recharging, 8)
	J.Buff.affect(hero, ArtifactRecharge):extend(8).ignoreHornOfPlenty = false

	self:onSpellused()
end

function WildEnergy:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function WildEnergy:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- WildEnergy.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.WildEnergy$Recipe", SimpleRecipe)
WildEnergy.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfRecharging, J.MetalShard)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 4

	self.output = WildEnergy
	self.outQuantity = OUT_QUANTITY
end

function Recipe:brew(ingredients: any): any
	J.Catalog.countUse(J.MetalShard)
	return SimpleRecipe.brew(self, ingredients)
end

return WildEnergy
