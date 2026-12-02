-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/brews/Brew.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Brew.doThrow selects a cell with Item's static thrower, as Item.doThrow does.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local Brew = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.Brew", Potion)

function Brew:actions(hero: any): any
	local actions = Potion.actions(self, hero)
	actions:remove(Potion.AC_DRINK)
	return actions
end

function Brew:defaultAction(): string?
	return J.Item.AC_THROW
end

function Brew:doThrow(hero: any)
	-- GameScene.selectCell(thrower)
	J.Item.doThrow(self, hero)
end

-- public abstract void shatter( int cell );
function Brew:shatter(_cell: number)
	error("abstract method Brew.shatter called on " .. tostring(Class.of(self)), 2)
end

function Brew:isKnown(): boolean
	return true
end

function Brew:value(): number
	return self._quantity * 60
end

function Brew:energyVal(): number
	return self._quantity * 12
end

return Brew
