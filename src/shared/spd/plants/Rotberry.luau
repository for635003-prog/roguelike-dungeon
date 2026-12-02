-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Rotberry.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Plant = J.Plant
local Rotberry = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Rotberry", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Rotberry$Seed", Plant.Seed)
Rotberry.Seed = Seed

function Rotberry:init()
	Plant.init(self)
	self.image = 0
	self.seedClass = Seed
end

function Rotberry:activate(ch: any)
	if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
		local AdrenalineSurge = J.AdrenalineSurge
		J.Buff.affect(ch, AdrenalineSurge):reset(1, AdrenalineSurge.DURATION)
	else
		J.GameScene.add(J.Blob.seed(self.pos, 100, J.ToxicGas))
	end
end

function Rotberry:wither()
	local Dungeon = J.Dungeon
	Dungeon.level:uproot(self.pos)

	if Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.get(self.pos):burst(J.LeafParticle.GENERAL, 6)
	end

	--seed always drops, no lotus benefit
	Dungeon.level:drop(Class.make(Seed), self.pos).sprite:drop()
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_ROTBERRY or 0

	self.plantClass = Rotberry

	self.unique = true
end

function Seed:value(): number
	return 30 * self._quantity
end

function Seed:energyVal(): number
	return 3 * self._quantity
end

return Rotberry
