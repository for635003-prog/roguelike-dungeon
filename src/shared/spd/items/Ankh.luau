-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Ankh.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Ankh = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Ankh", Item)

Ankh.AC_BLESS = "BLESS"

function Ankh:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.ANKH or 0

	--You tell the ankh no, don't revive me, and then it comes back to revive you again in another run.
	--I'm not sure if that's enthusiasm or passive-aggression.
	self.bones = true

	self.blessed = false
end

function Ankh:isUpgradable(): boolean
	return false
end

function Ankh:isIdentified(): boolean
	return true
end

function Ankh:actions(hero: any): any
	local actions = Item.actions(self, hero)
	local waterskin = hero.belongings:getItem(J.Waterskin)
	if waterskin ~= nil and waterskin:isFull() and not self.blessed then
		actions:add(Ankh.AC_BLESS)
	end
	return actions
end

function Ankh:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Ankh.AC_BLESS then
		local waterskin = hero.belongings:getItem(J.Waterskin)
		if waterskin ~= nil then
			self.blessed = true
			waterskin:empty()
			J.GLog.p(J.Messages.get(self, "bless"))
			hero:spend(1)
			hero:busy()

			J.Sample.INSTANCE:play(J.Assets.Sounds.DRINK)
			local Speck = J.Speck
			J.CellEmitter.get(hero.pos):start(Speck.factory(Speck.LIGHT), J.Jm.f32(0.2), 3)
			hero.sprite:operate(hero.pos)
		end
	end
end

function Ankh:desc(): string
	if self.blessed then
		return J.Messages.get(self, "desc_blessed")
	else
		return Item.desc(self)
	end
end

function Ankh:isBlessed(): boolean
	return self.blessed
end

function Ankh:bless()
	self.blessed = true
end

local WHITE: any = nil

function Ankh:glowing(): any
	if not self:isBlessed() then
		return nil
	end
	if WHITE == nil then
		WHITE = Class.make(J.ItemSprite.Glowing, 0xFFFFCC)
	end
	return WHITE
end

local BLESSED = "blessed"

function Ankh:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(BLESSED, self.blessed)
end

function Ankh:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.blessed = bundle:getBoolean(BLESSED)
end

function Ankh:value(): number
	return 50 * self._quantity
end

return Ankh
