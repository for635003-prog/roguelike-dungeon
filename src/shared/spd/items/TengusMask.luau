-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/TengusMask.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local TengusMask = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.TengusMask", Item)

local AC_WEAR = "WEAR"

function TengusMask:init()
	Item.init(self)
	self.stackable = false
	self._image = J.ItemSpriteSheet.MASK or 0

	self._defaultAction = AC_WEAR

	self.unique = true
end

function TengusMask:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(AC_WEAR)
	return actions
end

function TengusMask:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == AC_WEAR then
		Item.curUser = hero

		J.GameScene.show(Class.make(J.WndChooseSubclass, self, hero))
	end
end

function TengusMask:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	J.Badges.validateMastery()
	return Item.doPickUp(self, hero, pos)
end

function TengusMask:isUpgradable(): boolean
	return false
end

function TengusMask:isIdentified(): boolean
	return true
end

function TengusMask:choose(way: any)
	local curUser = Item.curUser
	self:detach(curUser.belongings.backpack)
	J.Catalog.countUse(Class.of(self))

	local Actor = J.Actor
	curUser:spend(Actor.TICK)
	curUser:busy()

	curUser.subClass = way
	J.Talent.initSubclassTalents(curUser)

	if way == J.HeroSubClass.ASSASSIN and curUser.invisible > 0 then
		J.Buff.affect(curUser, J.Preparation)
	end

	curUser.sprite:operate(curUser.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.MASTERY)

	local e = curUser.sprite:centerEmitter()
	e:pos(e.x - 2, e.y - 6, 4, 4)
	local Speck = J.Speck
	e:start(Speck.factory(Speck.MASK), J.Jm.f32(0.05), 20)
	J.GLog.p(J.Messages.get(self, "used"))
end

return TengusMask
