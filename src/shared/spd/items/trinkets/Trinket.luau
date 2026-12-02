-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/Trinket.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Every trinket's static hooks come in pairs in the original, `x()` for the hero's trinket and
-- `x(int level)`; in the port each pair is one function, `x(level?)`, and no level is the level
-- of the trinket the hero holds (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Trinket = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.Trinket", Item)

function Trinket:init()
	Item.init(self)
	self.levelKnown = true

	self.unique = true
end

function Trinket:isUpgradable(): boolean
	return false
end

-- protected abstract int upgradeEnergyCost();

function Trinket.trinketLevel(trinketType: any): number
	local Dungeon = J.Dungeon
	if Dungeon.hero == nil or Dungeon.hero.belongings == nil then
		return -1
	end

	local trinket = Dungeon.hero.belongings:getItem(trinketType)

	if trinket ~= nil then
		return trinket:buffedLvl()
	else
		return -1
	end
end

function Trinket:info(): string
	local info = Item.info(self)
	info ..= "\n\n" .. self:statsDesc()
	return info
end

-- public abstract String statsDesc();

function Trinket:energyVal(): number
	return 5
end

function Trinket:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.levelKnown = true
	self.cursedKnown = true --for pre-2.5 saves
end

-- ---------- PlaceHolder ----------

local PlaceHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.Trinket$PlaceHolder", Trinket)
Trinket.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.TRINKET_HOLDER or 0
end

function PlaceHolder:upgradeEnergyCost(): number
	return 0
end

function PlaceHolder:isSimilar(item: any): boolean
	return Class.isA(item, Trinket)
end

function PlaceHolder:info(): string
	return ""
end

function PlaceHolder:statsDesc(): string
	return ""
end

-- ---------- UpgradeTrinket ----------

local Recipe = J.Recipe
local UpgradeTrinket =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.Trinket$UpgradeTrinket", Recipe)
Trinket.UpgradeTrinket = UpgradeTrinket

function UpgradeTrinket:testIngredients(ingredients: any): boolean
	return ingredients:size() == 1 and Class.isA(ingredients:get(0), Trinket) and ingredients:get(0):level() < 3
end

function UpgradeTrinket:cost(ingredients: any): number
	return ingredients:get(0):upgradeEnergyCost()
end

function UpgradeTrinket:brew(ingredients: any): any
	local result = ingredients:get(0):duplicate()
	ingredients:get(0):quantity(0)
	result:upgrade()

	J.Catalog.countUse(Class.of(result))

	return result
end

function UpgradeTrinket:sampleOutput(ingredients: any): any
	return ingredients:get(0):duplicate():upgrade()
end

return Trinket
