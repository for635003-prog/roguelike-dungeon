-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfMastery.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The protected static identifiedByUse is PotionOfMastery.identifiedByUse. The field
-- `itemSelector`, an anonymous WndBag.ItemSelector, is made per potion as the original's field
-- initializer makes it; the confirm window is an anonymous WndOptions with onSelect and
-- onBackPressed assigned on the instance.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfMastery =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfMastery", ExoticPotion)

PotionOfMastery.identifiedByUse = false

local newItemSelector

function PotionOfMastery:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_MASTERY

	self.unique = true

	self.talentFactor = 2

	self.itemSelector = newItemSelector(self)
end

--need to override drink so that time isn't spent right away
function PotionOfMastery:drink(hero: any)
	if not self:isKnown() then
		self:identify()
		J.Item.curItem = self:detach(hero.belongings.backpack)
		PotionOfMastery.identifiedByUse = true
	else
		PotionOfMastery.identifiedByUse = false
	end

	J.GameScene.selectItem(self.itemSelector)
end

function newItemSelector(this: any): any
	local s = Class.make(J.WndBag.ItemSelector)

	s.textPrompt = function(_s: any): string
		return J.Messages.get(PotionOfMastery, "prompt")
	end

	s.itemSelectable = function(_s: any, item: any): boolean
		return (Class.isA(item, J.Weapon) and not Class.isA(item, J.SpiritBow) and not item.masteryPotionBonus)
			or (Class.isA(item, J.Armor) and not item.masteryPotionBonus)
	end

	s.onSelect = function(_s: any, item: any)
		local Item = J.Item
		local Messages = J.Messages
		if item == nil and PotionOfMastery.identifiedByUse then
			local wnd = Class.make(
				J.WndOptions,
				Class.make(J.ItemSprite, this),
				Messages.titleCase(this:name()),
				Messages.get(ExoticPotion, "warning"),
				Messages.get(ExoticPotion, "yes"),
				Messages.get(ExoticPotion, "no")
			)
			wnd.onSelect = function(_w: any, index: number)
				if index == 0 then
					Item.curUser:spendAndNext(1)
					PotionOfMastery.identifiedByUse = false
				elseif index == 1 then
					J.GameScene.selectItem(this.itemSelector)
				end
			end
			wnd.onBackPressed = function(_w: any) end
			J.GameScene.show(wnd)
		elseif item ~= nil then
			if Class.isA(item, J.Weapon) then
				item.masteryPotionBonus = true
				J.GLog.p(Messages.get(PotionOfMastery, "weapon_easier"))
			elseif Class.isA(item, J.Armor) then
				item.masteryPotionBonus = true
				J.GLog.p(Messages.get(PotionOfMastery, "armor_easier"))
			end
			Item.updateQuickslot()

			local curUser = Item.curUser
			J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
			curUser.sprite:operate(curUser.pos)

			if not PotionOfMastery.identifiedByUse then
				Item.curItem:detach(curUser.belongings.backpack)
			end
			PotionOfMastery.identifiedByUse = false

			if not this.anonymous then
				J.Catalog.countUse(PotionOfMastery)
				if J.Random.Float() < this.talentChance then
					J.Talent.onPotionUsed(curUser, curUser.pos, this.talentFactor)
				end
			end
		end
	end

	return s
end

return PotionOfMastery
