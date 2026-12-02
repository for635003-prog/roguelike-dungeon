-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/KingsCrown.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Belongings' field `armor` is `_armor` (section 9); HeroSprite.updateArmor is the hero sprite's
-- own.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local KingsCrown = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.KingsCrown", Item)

local AC_WEAR = "WEAR"

function KingsCrown:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.CROWN or 0

	self._defaultAction = AC_WEAR

	self.unique = true
end

function KingsCrown:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(AC_WEAR)
	return actions
end

function KingsCrown:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_WEAR then
		Item.curUser = hero
		if hero.belongings:armor() ~= nil then
			J.GameScene.show(Class.make(J.WndChooseAbility, self, hero.belongings:armor(), hero))
		else
			J.GLog.w(J.Messages.get(self, "naked"))
		end
	end
end

function KingsCrown:isUpgradable(): boolean
	return false
end

function KingsCrown:isIdentified(): boolean
	return true
end

function KingsCrown:upgradeArmor(hero: any, armor: any, ability: any)
	self:detach(hero.belongings.backpack)
	J.Catalog.countUse(Class.of(self))

	local Speck = J.Speck
	hero.sprite:emitter():burst(Speck.factory(Speck.CROWN), 12)
	hero:spend(J.Actor.TICK)
	hero:busy()

	if armor ~= nil then
		local GLog, Messages = J.GLog, J.Messages
		if Class.isA(ability, J.Ratmogrify) then
			GLog.p(Messages.get(self, "ratgraded"))
		else
			GLog.p(Messages.get(self, "upgraded"))
		end

		local classArmor = J.ClassArmor.upgrade_(hero, armor)
		if hero.belongings._armor == armor then
			hero.belongings._armor = classArmor
			hero.sprite:updateArmor()
			classArmor:activate(hero)
		else
			armor:detach(hero.belongings.backpack)
			classArmor:collect(hero.belongings.backpack)
		end
	end

	hero.armorAbility = ability
	J.Talent.initArmorTalents(hero)

	hero.sprite:operate(hero.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.MASTERY)
end

return KingsCrown
