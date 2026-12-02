-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/LiquidMetal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `Math.pow(1.35f, n)` is a double, multiplied into a float and stored as one (f32).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

--these aren't considered potions internally as most potion effects shouldn't apply to them
--mainly due to their high quantity
local Item = J.Item
local LiquidMetal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.LiquidMetal", Item)

local AC_APPLY = "APPLY"

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

local function onSelect(this: any, item: any)
	if item ~= nil and Class.isA(item, J.MissileWeapon) then
		local GLog, Messages, Catalog = J.GLog, J.Messages, J.Catalog
		local m = item

		local maxToUse = 5 * (m.tier + 1)
		maxToUse = f32(maxToUse * f32(1.35) ^ m:level())

		local durabilityPerMetal = f32(100 / maxToUse)

		--we remove a tiny amount here to account for rounding errors
		local percentDurabilityLost = f32(f32(0.999) - f32(m:durabilityLeft() / 100))
		local toUse = Jm.toInt(math.ceil(f32(maxToUse * percentDurabilityLost)))
		if
			toUse == 0
			or math.ceil(f32(m:durabilityLeft() / m:durabilityPerUse()))
				>= math.ceil(f32(J.MissileWeapon.MAX_DURABILITY / m:durabilityPerUse()))
		then
			if m:quantity() < m:defaultQuantity() then
				if f32(this:quantity() * durabilityPerMetal) >= m:durabilityPerUse() then
					m:quantity(m:quantity() + 1)
					if math.ceil(maxToUse) < this:quantity() then
						Catalog.countUses(LiquidMetal, Jm.toInt(math.ceil(maxToUse)))
						GLog.i(Messages.get(LiquidMetal, "apply", Jm.toInt(math.ceil(maxToUse))))
						this._quantity -= Jm.toInt(math.ceil(maxToUse))
					else
						Catalog.countUses(LiquidMetal, this:quantity())
						m:damage(100)
						m:repair(f32(f32(this:quantity() * durabilityPerMetal) - 1))
						GLog.i(Messages.get(LiquidMetal, "apply", this:quantity()))
						this:detachAll(J.Dungeon.hero.belongings.backpack)
					end
				else
					GLog.w(Messages.get(LiquidMetal, "already_fixed"))
					return
				end
			else
				GLog.w(Messages.get(LiquidMetal, "already_fixed"))
				return
			end
		elseif toUse < this:quantity() then
			Catalog.countUses(LiquidMetal, toUse)
			m:repair(f32(maxToUse * durabilityPerMetal))
			this:quantity(this:quantity() - toUse)
			GLog.i(Messages.get(LiquidMetal, "apply", toUse))
		else
			Catalog.countUses(LiquidMetal, this:quantity())
			m:repair(f32(this:quantity() * durabilityPerMetal))
			GLog.i(Messages.get(LiquidMetal, "apply", this:quantity()))
			this:detachAll(J.Dungeon.hero.belongings.backpack)
		end

		local curUser = Item.curUser
		curUser.sprite:operate(curUser.pos)
		J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
		Item.updateQuickslot()
		local Speck = J.Speck
		curUser.sprite:emitter():start(Speck.factory(Speck.LIGHT), f32(0.1), 10)
	end
end

function LiquidMetal:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.LIQUID_METAL or 0

	self.stackable = true

	self._defaultAction = AC_APPLY

	self.bones = true

	local this = self
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(LiquidMetal, "prompt")
	end
	selector.preferredBag = function(_s: any): any
		return J.MagicalHolster
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return Class.isA(item, J.MissileWeapon) and not Class.isA(item, J.Dart)
	end
	selector.onSelect = function(_s: any, item: any)
		onSelect(this, item)
	end
	self.itemSelector = selector
end

function LiquidMetal:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(AC_APPLY)
	return actions
end

function LiquidMetal:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_APPLY then
		Item.curUser = hero
		J.GameScene.selectItem(self.itemSelector)
	end
end

function LiquidMetal:onThrow(cell: number)
	local Dungeon = J.Dungeon
	if Dungeon.level.map[cell] == J.Terrain.WELL or Dungeon.level.pit[cell] then
		Item.onThrow(self, cell)
	else
		Dungeon.level:pressCell(cell)
		if Dungeon.level.heroFOV[cell] then
			J.GLog.i(J.Messages.get(J.Potion, "shatter"))
			J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
			J.Splash.at(cell, 0xBFBFBF, 5)
		end
	end
end

function LiquidMetal:isUpgradable(): boolean
	return false
end

function LiquidMetal:isIdentified(): boolean
	return true
end

function LiquidMetal:value(): number
	return self._quantity
end

-- ---------- Recipe ----------

local Recipe = J.Recipe
local MetalRecipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.LiquidMetal$Recipe", Recipe)
LiquidMetal.Recipe = MetalRecipe

local function metalQuantity(m: any): number
	local quantityPerWeapon = 5 * (m.tier + 1)
	if m:defaultQuantity() ~= 3 then
		quantityPerWeapon = f32(3 / m:defaultQuantity())
	end
	quantityPerWeapon = f32(quantityPerWeapon * f32(1.35) ^ math.min(5, m:level()))

	local quantity = m:quantity() - 1
	quantity = f32(quantity + f32(f32(0.25) + f32(f32(0.0075) * m:durabilityLeft())))

	return Jm.round(f32(quantity * quantityPerWeapon))
end

function MetalRecipe:testIngredients(ingredients: any): boolean
	return ingredients:size() == 1
		and Class.isA(ingredients:get(0), J.MissileWeapon)
		and ingredients:get(0).cursedKnown
		and not ingredients:get(0).cursed
end

function MetalRecipe:cost(_ingredients: any): number
	return 3
end

function MetalRecipe:brew(ingredients: any): any
	local result = self:sampleOutput(ingredients)
	local m = ingredients:get(0)
	if not m.levelKnown then
		result:quantity(metalQuantity(m))
	end

	m:quantity(0)
	J.Buff.affect(J.Dungeon.hero, J.MissileWeapon.UpgradedSetTracker).levelThresholds:put(m.setID, Jm.INT_MAX)

	return result
end

function MetalRecipe:sampleOutput(ingredients: any): any
	local m = ingredients:get(0)

	if m.levelKnown then
		return Class.make(LiquidMetal):quantity(metalQuantity(m))
	else
		return Class.make(LiquidMetal)
	end
end

return LiquidMetal
