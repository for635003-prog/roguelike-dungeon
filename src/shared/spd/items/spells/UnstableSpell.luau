-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/UnstableSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Class-keyed map `scrollChances` and the sets `nonCombatScrolls`, `combatScrolls` are
-- made by the static initializer. The map iterates in put order (docs/PORTING.md section 4); the
-- original's iterates in identity-hash order, which no two JVM runs share, so which scroll a draw
-- names can differ from one original run to the next, while the draws themselves match.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Spell = J.Spell
local UnstableSpell = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.UnstableSpell", Spell)

UnstableSpell.scrollChances = nil :: any
UnstableSpell.nonCombatScrolls = nil :: any
UnstableSpell.combatScrolls = nil :: any

function UnstableSpell.__clinit()
	local scrollChances = Class.make(J.HashMap)
	scrollChances:put(J.ScrollOfIdentify, 3)
	scrollChances:put(J.ScrollOfRemoveCurse, 2)
	scrollChances:put(J.ScrollOfMagicMapping, 2)
	scrollChances:put(J.ScrollOfMirrorImage, 2)
	scrollChances:put(J.ScrollOfRecharging, 2)
	scrollChances:put(J.ScrollOfLullaby, 2)
	scrollChances:put(J.ScrollOfRetribution, 2)
	scrollChances:put(J.ScrollOfRage, 2)
	scrollChances:put(J.ScrollOfTeleportation, 2)
	scrollChances:put(J.ScrollOfTerror, 2)
	scrollChances:put(J.ScrollOfTransmutation, 1)
	UnstableSpell.scrollChances = scrollChances

	local nonCombatScrolls = Class.make(J.HashSet)
	nonCombatScrolls:add(J.ScrollOfIdentify)
	nonCombatScrolls:add(J.ScrollOfRemoveCurse)
	nonCombatScrolls:add(J.ScrollOfMagicMapping)
	nonCombatScrolls:add(J.ScrollOfRecharging)
	nonCombatScrolls:add(J.ScrollOfLullaby)
	nonCombatScrolls:add(J.ScrollOfTeleportation)
	nonCombatScrolls:add(J.ScrollOfTransmutation)
	UnstableSpell.nonCombatScrolls = nonCombatScrolls

	local combatScrolls = Class.make(J.HashSet)
	combatScrolls:add(J.ScrollOfMirrorImage)
	combatScrolls:add(J.ScrollOfRecharging)
	combatScrolls:add(J.ScrollOfLullaby)
	combatScrolls:add(J.ScrollOfRetribution)
	combatScrolls:add(J.ScrollOfRage)
	combatScrolls:add(J.ScrollOfTeleportation)
	combatScrolls:add(J.ScrollOfTerror)
	UnstableSpell.combatScrolls = combatScrolls
end

function UnstableSpell:init()
	Spell.init(self)
	self._image = J.ItemSpriteSheet.UNSTABLE_SPELL
end

function UnstableSpell:onCast(hero: any)
	local Item = J.Item
	local Random = J.Random

	self:detach(Item.curUser.belongings.backpack)
	Item.updateQuickslot()

	local scrollChances = UnstableSpell.scrollChances
	local s = Item.newInstance(Random.chancesMap(scrollChances))

	--reroll the scroll until it is relevant for the situation (whether there are visible enemies)
	if hero:visibleEnemies() == 0 then
		while not UnstableSpell.nonCombatScrolls:contains(Class.of(s)) do
			s = Item.newInstance(Random.chancesMap(scrollChances))
		end
	else
		while not UnstableSpell.combatScrolls:contains(Class.of(s)) do
			s = Item.newInstance(Random.chancesMap(scrollChances))
		end
	end

	s:anonymize()
	s.talentFactor = 1
	s.talentChance = s.talentFactor
	Item.curItem = s
	s:doRead()

	J.Catalog.countUse(Class.of(self))
	--don't trigger talents, as they'll be triggered by the scroll
end

--lower values, as it's cheaper to make
function UnstableSpell:value(): number
	return 40 * self._quantity
end

function UnstableSpell:energyVal(): number
	return 8 * self._quantity
end

-- ---------- UnstableSpell.Recipe ----------

local BaseRecipe = J.Recipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.UnstableSpell$Recipe", BaseRecipe)
UnstableSpell.Recipe = Recipe

function Recipe:testIngredients(ingredients: any): boolean
	local regToExo = J.ExoticScroll.regToExo
	local scroll = false
	local stone = false
	for _, i in ingredients do
		if Class.isA(i, J.Runestone) then
			stone = true
			--if it is a regular or exotic potion
		elseif regToExo:containsKey(Class.of(i)) or regToExo:containsValue(Class.of(i)) then
			scroll = true
		end
	end
	return scroll and stone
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
	return Class.make(UnstableSpell)
end

return UnstableSpell
