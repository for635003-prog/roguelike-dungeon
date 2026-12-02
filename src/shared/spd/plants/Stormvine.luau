-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Stormvine.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Stormvine = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Stormvine", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Stormvine$Seed", Plant.Seed)
Stormvine.Seed = Seed

function Stormvine:init()
	Plant.init(self)
	self.image = 5
	self.seedClass = Seed
end

function Stormvine:activate(ch: any)
	local Buff = J.Buff

	if ch ~= nil then
		if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
			local Levitation = J.Levitation
			Buff.affect(ch, Levitation, Jm.f32(Levitation.DURATION / 2))
		else
			if Class.isA(ch, J.Mob) then
				local HazardAssistTracker = J.Trap.HazardAssistTracker
				Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
			end
			local Vertigo = J.Vertigo
			Buff.affect(ch, Vertigo, Vertigo.DURATION)
		end
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_STORMVINE or 0

	self.plantClass = Stormvine
end

return Stormvine
