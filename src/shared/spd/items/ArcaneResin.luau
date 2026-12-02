-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/ArcaneResin.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local ArcaneResin = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.ArcaneResin", Item)

local AC_APPLY = "APPLY"

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

function ArcaneResin:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.ARCANE_RESIN or 0

	self.stackable = true

	self._defaultAction = AC_APPLY

	self.bones = true

	local this = self
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(ArcaneResin, "prompt")
	end
	selector.preferredBag = function(_s: any): any
		return J.MagicalHolster
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return Class.isA(item, J.Wand) and item:isIdentified()
	end
	selector.onSelect = function(_s: any, item: any)
		if item ~= nil and Class.isA(item, J.Wand) then
			local GLog, Messages = J.GLog, J.Messages
			local w = item

			if w:level() >= 3 then
				GLog.w(Messages.get(ArcaneResin, "level_too_high"))
				return
			end

			local resinToUse = w:level() + 1

			if this:quantity() < resinToUse then
				GLog.w(Messages.get(ArcaneResin, "not_enough"))
			else
				J.Catalog.countUses(ArcaneResin, resinToUse)
				if resinToUse < this:quantity() then
					this:quantity(this:quantity() - resinToUse)
				else
					this:detachAll(J.Dungeon.hero.belongings.backpack)
				end

				w.resinBonus += 1
				w.curCharges += 1
				w:updateLevel()
				Item.updateQuickslot()

				local curUser = Item.curUser
				curUser.sprite:operate(curUser.pos)
				J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
				local Speck = J.Speck
				curUser.sprite:emitter():start(Speck.factory(Speck.UP), J.Jm.f32(0.2), 3)

				curUser:spendAndNext(J.Actor.TICK)
				GLog.p(Messages.get(ArcaneResin, "apply"))
			end
		end
	end
	self.itemSelector = selector
end

function ArcaneResin:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(AC_APPLY)
	return actions
end

function ArcaneResin:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_APPLY then
		Item.curUser = hero
		J.GameScene.selectItem(self.itemSelector)
	end
end

function ArcaneResin:isUpgradable(): boolean
	return false
end

function ArcaneResin:isIdentified(): boolean
	return true
end

function ArcaneResin:value(): number
	return 30 * self:quantity()
end

-- ---------- Recipe ----------

local Recipe = J.Recipe
local ResinRecipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.ArcaneResin$Recipe", Recipe)
ArcaneResin.Recipe = ResinRecipe

local function resinQuantity(w: any): number
	local level = w:level() - w.resinBonus
	local quantity = 2 * (level + 1)

	local hero = J.Dungeon.hero
	local Talent = J.Talent
	if hero.heroClass ~= J.HeroClass.MAGE and hero:hasTalent(Talent.WAND_PRESERVATION) then
		quantity += hero:pointsInTalent(Talent.WAND_PRESERVATION)
	end
	return quantity
end

function ResinRecipe:testIngredients(ingredients: any): boolean
	return ingredients:size() == 1
		and Class.isA(ingredients:get(0), J.Wand)
		and ingredients:get(0).cursedKnown
		and not ingredients:get(0).cursed
end

function ResinRecipe:cost(_ingredients: any): number
	return 5
end

function ResinRecipe:brew(ingredients: any): any
	local result = self:sampleOutput(ingredients)
	local w = ingredients:get(0)

	if not w.levelKnown then
		result:quantity(resinQuantity(w))
	end
	w:quantity(0)

	return result
end

function ResinRecipe:sampleOutput(ingredients: any): any
	local w = ingredients:get(0)

	if w.levelKnown then
		return Class.make(ArcaneResin):quantity(resinQuantity(w))
	else
		return Class.make(ArcaneResin)
	end
end

return ArcaneResin
