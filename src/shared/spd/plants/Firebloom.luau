-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Firebloom.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Firebloom = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Firebloom", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Firebloom$Seed", Plant.Seed)
Firebloom.Seed = Seed

function Firebloom:init()
	Plant.init(self)
	self.image = 1
	self.seedClass = Seed
end

function Firebloom:activate(ch: any)
	local Buff = J.Buff

	if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
		local FireImbue = J.FireImbue
		Buff.affect(ch, FireImbue):set(Jm.f32(FireImbue.DURATION * Jm.f32(0.3)))
	end

	if Class.isA(ch, J.Mob) then
		local HazardAssistTracker = J.Trap.HazardAssistTracker
		Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
	end

	J.GameScene.add(J.Blob.seed(self.pos, 2, J.Fire))

	if J.Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.get(self.pos):burst(J.FlameParticle.FACTORY, 5)
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_FIREBLOOM or 0

	self.plantClass = Firebloom
end

return Firebloom
