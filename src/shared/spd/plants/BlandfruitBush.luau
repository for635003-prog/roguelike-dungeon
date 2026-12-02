-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/BlandfruitBush.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Plant = J.Plant
local BlandfruitBush = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.BlandfruitBush", Plant)

function BlandfruitBush:init()
	Plant.init(self)
	self.image = 12
end

function BlandfruitBush:activate(_ch: any)
	J.Dungeon.level:drop(Class.make(J.Blandfruit), self.pos).sprite:drop()
end

--seed is never dropped
local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.BlandfruitBush$Seed", Plant.Seed)
BlandfruitBush.Seed = Seed

function Seed:init()
	Plant.Seed.init(self)
	self.plantClass = BlandfruitBush
end

return BlandfruitBush
