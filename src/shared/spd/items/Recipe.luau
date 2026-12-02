-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Recipe.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- SimpleRecipe's field `cost` shares its name with the method `cost(ingredients)`, so the field is
-- `_cost` (docs/PORTING.md section 3).
--
-- The static recipe tables name recipe classes nested in about thirty item classes. They are made
-- on first use (Recipe.tables()), in the original's order.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Recipe")

function Recipe:init() end

-- public abstract boolean testIngredients(ArrayList<Item> ingredients);
-- public abstract int cost(ArrayList<Item> ingredients);
-- public abstract Item brew(ArrayList<Item> ingredients);
-- public abstract Item sampleOutput(ArrayList<Item> ingredients);

-- ---------- SimpleRecipe ----------

--subclass for the common situation of a recipe with static inputs and outputs
local SimpleRecipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Recipe$SimpleRecipe", Recipe)
Recipe.SimpleRecipe = SimpleRecipe

function SimpleRecipe:init()
	Recipe.init(self)
	--*** These elements must be filled in by subclasses
	self.inputs = nil --each class should be unique
	self.inQuantity = nil

	self._cost = 0

	self.output = nil
	self.outQuantity = 0
	--***
end

local function clone(a: any): any
	local c = J.JArray.new(a.length, 0)
	for i = 0, a.length - 1 do
		c[i] = a[i]
	end
	return c
end

--gets a simple list of items based on inputs
function SimpleRecipe:getIngredients(): any
	local result = Class.make(J.ArrayList)
	for i = 0, self.inputs.length - 1 do
		local ingredient = J.Item.newInstance(self.inputs[i])
		ingredient:quantity(self.inQuantity[i])
		result:add(ingredient)
	end
	return result
end

function SimpleRecipe:testIngredients(ingredients: any): boolean
	local needed = clone(self.inQuantity)

	for _, ingredient in ingredients do
		if not ingredient:isIdentified() then
			return false
		end
		for i = 0, self.inputs.length - 1 do
			if Class.of(ingredient) == self.inputs[i] then
				needed[i] -= ingredient:quantity()
				break
			end
		end
	end

	for _, i in needed do
		if i > 0 then
			return false
		end
	end

	return true
end

function SimpleRecipe:cost(_ingredients: any): number
	return self._cost
end

function SimpleRecipe:brew(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	local needed = clone(self.inQuantity)

	for _, ingredient in ingredients do
		for i = 0, self.inputs.length - 1 do
			if Class.of(ingredient) == self.inputs[i] and needed[i] > 0 then
				if needed[i] <= ingredient:quantity() then
					ingredient:quantity(ingredient:quantity() - needed[i])
					needed[i] = 0
				else
					needed[i] -= ingredient:quantity()
					ingredient:quantity(0)
				end
			end
		end
	end

	--sample output and real output are identical in this case.
	return self:sampleOutput(nil)
end

--ingredients are ignored, as output doesn't vary
function SimpleRecipe:sampleOutput(_ingredients: any): any
	local ok, result = pcall(function()
		local item = J.Item.newInstance(self.output)
		item:quantity(self.outQuantity)
		return item
	end)
	if not ok then
		J.ShatteredPixelDungeon.reportException(result)
		return nil
	end
	return result
end

--*******
-- Static members
--*******

local ONE_INGREDIENT = {
	"Scroll$ScrollToStone",
	"ExoticPotion$PotionToExotic",
	"ExoticScroll$ScrollToExotic",
	"ArcaneResin$Recipe",
	"LiquidMetal$Recipe",
	"BlizzardBrew$Recipe",
	"InfernalBrew$Recipe",
	"AquaBrew$Recipe",
	"ShockingBrew$Recipe",
	"ElixirOfDragonsBlood$Recipe",
	"ElixirOfIcyTouch$Recipe",
	"ElixirOfToxicEssence$Recipe",
	"ElixirOfMight$Recipe",
	"ElixirOfFeatherFall$Recipe",
	"MagicalInfusion$Recipe",
	"BeaconOfReturning$Recipe",
	"PhaseShift$Recipe",
	"Recycle$Recipe",
	"TelekineticGrab$Recipe",
	"SummonElemental$Recipe",
	"StewedMeat$oneMeat",
	"TrinketCatalyst$Recipe",
	"Trinket$UpgradeTrinket",
}

local TWO_INGREDIENTS = {
	"Blandfruit$CookFruit",
	"Bomb$EnhanceBomb",
	"UnstableBrew$Recipe",
	"CausticBrew$Recipe",
	"ElixirOfArcaneArmor$Recipe",
	"ElixirOfAquaticRejuvenation$Recipe",
	"ElixirOfHoneyedHealing$Recipe",
	"UnstableSpell$Recipe",
	"Alchemize$Recipe",
	"CurseInfusion$Recipe",
	"ReclaimTrap$Recipe",
	"WildEnergy$Recipe",
	"StewedMeat$twoMeat",
}

local THREE_INGREDIENTS = {
	"Potion$SeedToPotion",
	"StewedMeat$threeMeat",
	"MeatPie$Recipe",
}

-- a recipe class nested in its item
local function recipeClass(name: string): any
	local outer, inner = string.match(name, "^([^%$]+)%$(.+)$")
	return J[outer :: string][inner :: string]
end

local function make(names: { string }): any
	local out = {}
	for _, n in names do
		table.insert(out, Class.make(recipeClass(n)))
	end
	return out
end

local variableRecipes: { any } = {
	--none for now
}
local oneIngredientRecipes: { any }? = nil
local twoIngredientRecipes: { any }? = nil
local threeIngredientRecipes: { any }? = nil

-- the three static tables, made on first use from the recipe classes that are ported
function Recipe.tables(): ({ any }, { any }, { any })
	if oneIngredientRecipes == nil then
		oneIngredientRecipes = make(ONE_INGREDIENT)
		twoIngredientRecipes = make(TWO_INGREDIENTS)
		threeIngredientRecipes = make(THREE_INGREDIENTS)
	end
	return oneIngredientRecipes :: any, twoIngredientRecipes :: any, threeIngredientRecipes :: any
end

function Recipe.findRecipes(ingredients: any): any
	local result = Class.make(J.ArrayList)
	local one, two, three = Recipe.tables()

	for _, recipe in variableRecipes do
		if recipe:testIngredients(ingredients) then
			result:add(recipe)
		end
	end

	if ingredients:size() == 1 then
		for _, recipe in one do
			if recipe:testIngredients(ingredients) then
				result:add(recipe)
			end
		end
	elseif ingredients:size() == 2 then
		for _, recipe in two do
			if recipe:testIngredients(ingredients) then
				result:add(recipe)
			end
		end
	elseif ingredients:size() == 3 then
		for _, recipe in three do
			if recipe:testIngredients(ingredients) then
				result:add(recipe)
			end
		end
	end

	return result
end

function Recipe.usableInRecipe(item: any): boolean
	--only upgradeable thrown weapons and wands allowed among equipment items
	if Class.isA(item, J.EquipableItem) then
		return item.cursedKnown and not item.cursed and Class.isA(item, J.MissileWeapon) and item:isUpgradable()
	elseif Class.isA(item, J.Wand) then
		return item.cursedKnown and not item.cursed
	else
		--other items can be unidentified, but not cursed
		return not item.cursed
	end
end

return Recipe
