-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/CurseInfusion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local InventorySpell = J.InventorySpell
local CurseInfusion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.CurseInfusion", InventorySpell)

local OUT_QUANTITY = 4

function CurseInfusion:init()
	InventorySpell.init(self)
	self._image = J.ItemSpriteSheet.CURSE_INFUSE
	self.talentChance = f32(1 / OUT_QUANTITY)
end

function CurseInfusion:usableOnItem(item: any): boolean
	return (Class.isA(item, J.EquipableItem) and item:isUpgradable())
		or Class.isA(item, J.Wand)
		or Class.isA(item, J.SpiritBow)
end

function CurseInfusion:onItemSelected(item: any)
	local curUser = J.Item.curUser
	J.CellEmitter.get(curUser.pos):burst(J.ShadowParticle.UP, 5)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)

	item.cursed = true
	if Class.isA(item, J.Weapon) then
		local w = item
		if w.enchantment ~= nil then
			--if we are freshly applying curse infusion, don't replace an existing curse
			if w:hasGoodEnchant() or w.curseInfusionBonus then
				w:enchant(J.Weapon.Enchantment.randomCurse(Class.of(w.enchantment)))
			end
		else
			w:enchant(J.Weapon.Enchantment.randomCurse())
		end
		w.curseInfusionBonus = true
		if Class.isA(w, J.MagesStaff) then
			w:updateWand(true)
		end
	elseif Class.isA(item, J.Armor) then
		local a = item
		if a.glyph ~= nil then
			--if we are freshly applying curse infusion, don't replace an existing curse
			if a:hasGoodGlyph() or a.curseInfusionBonus then
				a:inscribe(J.Armor.Glyph.randomCurse(Class.of(a.glyph)))
			end
		else
			a:inscribe(J.Armor.Glyph.randomCurse())
		end
		a.curseInfusionBonus = true
	elseif Class.isA(item, J.Wand) then
		item.curseInfusionBonus = true
		item:updateLevel()
	elseif Class.isA(item, J.RingOfMight) then
		curUser:updateHT(false)
	end
	J.Badges.validateItemLevelAquired(item)
	J.Item.updateQuickslot()
end

function CurseInfusion:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function CurseInfusion:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- CurseInfusion.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.CurseInfusion$Recipe", SimpleRecipe)
CurseInfusion.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfRemoveCurse, J.MetalShard)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 6

	self.output = CurseInfusion
	self.outQuantity = OUT_QUANTITY
end

function Recipe:brew(ingredients: any): any
	J.Catalog.countUse(J.MetalShard)
	return SimpleRecipe.brew(self, ingredients)
end

return CurseInfusion
