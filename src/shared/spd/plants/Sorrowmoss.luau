-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Sorrowmoss.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Sorrowmoss = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Sorrowmoss", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Sorrowmoss$Seed", Plant.Seed)
Sorrowmoss.Seed = Seed

function Sorrowmoss:init()
	Plant.init(self)
	self.image = 6
	self.seedClass = Seed
end

function Sorrowmoss:activate(ch: any)
	local Buff = J.Buff

	if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
		local ToxicImbue = J.ToxicImbue
		Buff.affect(ch, ToxicImbue):set(Jm.f32(ToxicImbue.DURATION * Jm.f32(0.3)))
	end

	if ch ~= nil then
		if Class.isA(ch, J.Mob) then
			local HazardAssistTracker = J.Trap.HazardAssistTracker
			Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
		end
		Buff.affect(ch, J.Poison):set(6 + Jm.round(Jm.f32(2 * J.Dungeon.scalingDepth() / 3)))
	end

	if J.Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.center(self.pos):burst(J.PoisonParticle.SPLASH, 3)
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_SORROWMOSS or 0

	self.plantClass = Sorrowmoss
end

return Sorrowmoss
