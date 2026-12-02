-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/brews/UnstableBrew.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static potionChances is a HashMap keyed by class: Java iterates it in identity-hash
-- order, which no two runs share, and the port in insertion order (docs/PORTING.md section 4). Which
-- potion a draw names is not the original's (as for SecretLaboratoryRoom, section 8). apply and
-- shatter draw again while the potion drawn is the wrong kind, so the number of draws, and the
-- shared generator after the brew, can differ from a Java run as well.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Brew = J.Brew
local UnstableBrew = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.UnstableBrew", Brew)

function UnstableBrew:init()
	Brew.init(self)
	self._image = J.ItemSpriteSheet.BREW_UNSTABLE
end

function UnstableBrew:actions(hero: any): any
	local actions = Brew.actions(self, hero)
	actions:add(J.Potion.AC_DRINK)
	return actions
end

function UnstableBrew:defaultAction(): string?
	return J.Potion.AC_CHOOSE
end

local potionChances: any = nil

function UnstableBrew.__clinit()
	potionChances = Class.make(J.HashMap)
	potionChances:put(J.PotionOfHealing, 3)
	potionChances:put(J.PotionOfMindVision, 2)
	potionChances:put(J.PotionOfFrost, 2)
	potionChances:put(J.PotionOfLiquidFlame, 2)
	potionChances:put(J.PotionOfToxicGas, 2)
	potionChances:put(J.PotionOfHaste, 2)
	potionChances:put(J.PotionOfInvisibility, 2)
	potionChances:put(J.PotionOfLevitation, 2)
	potionChances:put(J.PotionOfParalyticGas, 2)
	potionChances:put(J.PotionOfPurity, 2)
	potionChances:put(J.PotionOfExperience, 1)
end

-- the private static potionChances (for specs)
function UnstableBrew.potionChances(): any
	return potionChances
end

function UnstableBrew:apply(hero: any)
	local Dungeon, Challenges = J.Dungeon, J.Challenges
	local Reflection, Random = J.Reflection, J.Random
	--Don't allow this to roll healing in pharma
	if Dungeon.isChallenged(Challenges.NO_HEALING) then
		potionChances:put(J.PotionOfHealing, 0)
	end

	local p = Reflection.newInstance(Random.chancesMap(potionChances))

	--reroll the potion if it wasn't a good potion to drink
	local mustThrowPots = J.Potion.throwSets()
	while mustThrowPots:contains(Class.of(p)) do
		p = Reflection.newInstance(Random.chancesMap(potionChances))
	end

	p:anonymize()
	p:apply(hero)

	if Dungeon.isChallenged(Challenges.NO_HEALING) then
		potionChances:put(J.PotionOfHealing, 3)
	end
end

function UnstableBrew:shatter(cell: number)
	local Reflection, Random = J.Reflection, J.Random
	local p = Reflection.newInstance(Random.chancesMap(potionChances))

	--reroll the potion if it wasn't a 'harmful' potion to throw
	--levitation does harm enemies, but purity doesn't so it's skipped here
	local mustThrowPots = J.Potion.throwSets()
	while not mustThrowPots:contains(Class.of(p)) and not Class.isA(p, J.PotionOfLevitation) do
		p = Reflection.newInstance(Random.chancesMap(potionChances))
	end

	p:anonymize()
	J.Item.curItem = p
	p:shatter(cell)
end

function UnstableBrew:isKnown(): boolean
	return true
end

--lower values, as it's cheaper to make
function UnstableBrew:value(): number
	return 40 * self._quantity
end

function UnstableBrew:energyVal(): number
	return 8 * self._quantity
end

-- ---------- Recipe ----------

local BaseRecipe = J.Recipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.UnstableBrew$Recipe", BaseRecipe)
UnstableBrew.Recipe = Recipe

function Recipe:testIngredients(ingredients: any): boolean
	local potion = false
	local seed = false

	local regToExo = J.ExoticPotion.regToExo
	for _, i in ingredients do
		if Class.isA(i, J.Plant.Seed) then
			seed = true
			--if it is a regular or exotic potion
		elseif regToExo:containsKey(Class.of(i)) or regToExo:containsValue(Class.of(i)) then
			potion = true
		end
	end

	return potion and seed
end

function Recipe:cost(_ingredients: any): number
	return 1
end

function Recipe:brew(ingredients: any): any
	for _, i in ingredients do
		i:quantity(i:quantity() - 1)
	end

	return self:sampleOutput(nil)
end

function Recipe:sampleOutput(_ingredients: any): any
	return Class.make(UnstableBrew)
end

return UnstableBrew
