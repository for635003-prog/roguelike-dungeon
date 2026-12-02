-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/Elixir.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local Elixir = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.Elixir", Potion)

-- public abstract void apply( Hero hero );
function Elixir:apply(_hero: any)
	error("abstract method Elixir.apply called on " .. tostring(Class.of(self)), 2)
end

function Elixir:isKnown(): boolean
	return true
end

function Elixir:value(): number
	return self._quantity * 60
end

function Elixir:energyVal(): number
	return self._quantity * 12
end

return Elixir
