-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/ExoticPotion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static maps regToExo and exoToReg name ExoticPotion's own subclasses, so they are filled by
-- the static initializer (__clinit), which J runs once those classes have loaded.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local ExoticPotion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.ExoticPotion", Potion)

function ExoticPotion:init()
	Potion.init(self)
	--sprite = equivalent potion sprite but one row down
end

ExoticPotion.regToExo = nil :: any
ExoticPotion.exoToReg = nil :: any

function ExoticPotion.__clinit()
	local regToExo = Class.make(J.LinkedHashMap)
	local exoToReg = Class.make(J.LinkedHashMap)

	regToExo:put(J.PotionOfStrength, J.PotionOfMastery)
	exoToReg:put(J.PotionOfMastery, J.PotionOfStrength)

	regToExo:put(J.PotionOfHealing, J.PotionOfShielding)
	exoToReg:put(J.PotionOfShielding, J.PotionOfHealing)

	regToExo:put(J.PotionOfMindVision, J.PotionOfMagicalSight)
	exoToReg:put(J.PotionOfMagicalSight, J.PotionOfMindVision)

	regToExo:put(J.PotionOfFrost, J.PotionOfSnapFreeze)
	exoToReg:put(J.PotionOfSnapFreeze, J.PotionOfFrost)

	regToExo:put(J.PotionOfLiquidFlame, J.PotionOfDragonsBreath)
	exoToReg:put(J.PotionOfDragonsBreath, J.PotionOfLiquidFlame)

	regToExo:put(J.PotionOfToxicGas, J.PotionOfCorrosiveGas)
	exoToReg:put(J.PotionOfCorrosiveGas, J.PotionOfToxicGas)

	regToExo:put(J.PotionOfHaste, J.PotionOfStamina)
	exoToReg:put(J.PotionOfStamina, J.PotionOfHaste)

	regToExo:put(J.PotionOfInvisibility, J.PotionOfShroudingFog)
	exoToReg:put(J.PotionOfShroudingFog, J.PotionOfInvisibility)

	regToExo:put(J.PotionOfLevitation, J.PotionOfStormClouds)
	exoToReg:put(J.PotionOfStormClouds, J.PotionOfLevitation)

	regToExo:put(J.PotionOfParalyticGas, J.PotionOfEarthenArmor)
	exoToReg:put(J.PotionOfEarthenArmor, J.PotionOfParalyticGas)

	regToExo:put(J.PotionOfPurity, J.PotionOfCleansing)
	exoToReg:put(J.PotionOfCleansing, J.PotionOfPurity)

	regToExo:put(J.PotionOfExperience, J.PotionOfDivineInspiration)
	exoToReg:put(J.PotionOfDivineInspiration, J.PotionOfExperience)

	ExoticPotion.regToExo = regToExo
	ExoticPotion.exoToReg = exoToReg
end

function ExoticPotion:isKnown(): boolean
	local handler = Potion.handler
	return self.anonymous or (handler ~= nil and handler:isKnown(ExoticPotion.exoToReg:get(Class.of(self))))
end

function ExoticPotion:setKnown()
	if not self:isKnown() then
		Potion.handler:know(ExoticPotion.exoToReg:get(Class.of(self)))
		J.Item.updateQuickslot()
	end
end

function ExoticPotion:reset()
	Potion.reset(self)
	local handler = Potion.handler
	local reg = ExoticPotion.exoToReg:get(Class.of(self))
	if handler ~= nil and handler:contains(reg) then
		self._image = handler:image(reg) + 16
		self.color = handler:label(reg)
	end
end

--20 gold more than its none-exotic equivalent
function ExoticPotion:value(): number
	return (J.Reflection.newInstance(ExoticPotion.exoToReg:get(Class.of(self))):value() + 20) * self._quantity
end

--4 more energy than its none-exotic equivalent
function ExoticPotion:energyVal(): number
	return (J.Reflection.newInstance(ExoticPotion.exoToReg:get(Class.of(self))):energyVal() + 4) * self._quantity
end

-- ---------- PotionToExotic ----------

local Recipe = J.Recipe
local PotionToExotic =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.ExoticPotion$PotionToExotic", Recipe)
ExoticPotion.PotionToExotic = PotionToExotic

function PotionToExotic:testIngredients(ingredients: any): boolean
	if ingredients:size() == 1 and ExoticPotion.regToExo:containsKey(Class.of(ingredients:get(0))) then
		return true
	end

	return false
end

function PotionToExotic:cost(_ingredients: any): number
	return 4
end

function PotionToExotic:brew(ingredients: any): any
	for _, i in ingredients do
		i:quantity(i:quantity() - 1)
	end

	return J.Reflection.newInstance(ExoticPotion.regToExo:get(Class.of(ingredients:get(0))))
end

function PotionToExotic:sampleOutput(ingredients: any): any
	return J.Reflection.newInstance(ExoticPotion.regToExo:get(Class.of(ingredients:get(0))))
end

return ExoticPotion
