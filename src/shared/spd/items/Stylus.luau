-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Stylus.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Stylus = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Stylus", Item)

local TIME_TO_INSCRIBE = 2

local AC_INSCRIBE = "INSCRIBE"

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

function Stylus:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.STYLUS or 0

	self.stackable = true

	self._defaultAction = AC_INSCRIBE

	self.bones = true

	local this = self
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(Stylus, "prompt")
	end
	selector.preferredBag = function(_s: any): any
		return J.Belongings.Backpack
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return Class.isA(item, J.Armor)
	end
	selector.onSelect = function(_s: any, item: any)
		if item ~= nil then
			this:inscribe(item)
		end
	end
	self.itemSelector = selector
end

function Stylus:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(AC_INSCRIBE)
	return actions
end

function Stylus:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_INSCRIBE then
		Item.curUser = hero
		J.GameScene.selectItem(self.itemSelector)
	end
end

function Stylus:isUpgradable(): boolean
	return false
end

function Stylus:isIdentified(): boolean
	return true
end

function Stylus:inscribe(armor: any)
	local GLog, Messages = J.GLog, J.Messages
	if not armor.cursedKnown then
		GLog.w(Messages.get(self, "identify"))
		return
	elseif armor.cursed or armor:hasCurseGlyph() then
		GLog.w(Messages.get(self, "cursed"))
		return
	end

	local curUser = Item.curUser
	self:detach(curUser.belongings.backpack)
	J.Catalog.countUse(Class.of(self))

	GLog.w(Messages.get(self, "inscribed"))

	armor:inscribe()

	curUser.sprite:operate(curUser.pos)
	curUser.sprite:centerEmitter():start(J.PurpleParticle.BURST, J.Jm.f32(0.05), 10)
	J.Enchanting.show(curUser, armor)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)

	curUser:spend(TIME_TO_INSCRIBE)
	curUser:busy()
end

function Stylus:value(): number
	return 30 * self._quantity
end

return Stylus
