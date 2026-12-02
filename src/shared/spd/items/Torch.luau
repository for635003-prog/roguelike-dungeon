-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Torch.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Torch = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Torch", Item)

Torch.AC_LIGHT = "LIGHT"

Torch.TIME_TO_LIGHT = 1

function Torch:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.TORCH or 0

	self.stackable = true

	self._defaultAction = Torch.AC_LIGHT
end

function Torch:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Torch.AC_LIGHT)
	return actions
end

function Torch:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Torch.AC_LIGHT then
		hero:spend(Torch.TIME_TO_LIGHT)
		hero:busy()

		hero.sprite:operate(hero.pos)

		self:detach(hero.belongings.backpack)
		J.Catalog.countUse(Class.of(self))

		local Light = J.Light
		J.Buff.affect(hero, Light, Light.DURATION)
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)

		local emitter = hero.sprite:centerEmitter()
		emitter:start(J.FlameParticle.FACTORY, J.Jm.f32(0.2), 3)
	end
end

function Torch:isUpgradable(): boolean
	return false
end

function Torch:isIdentified(): boolean
	return true
end

function Torch:value(): number
	return 8 * self._quantity
end

return Torch
