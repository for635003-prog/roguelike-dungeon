-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Icecap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Icecap = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Icecap", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Icecap$Seed", Plant.Seed)
Icecap.Seed = Seed

function Icecap:init()
	Plant.init(self)
	self.image = 4
	self.seedClass = Seed
end

function Icecap:activate(ch: any)
	local Buff = J.Buff
	local Actor = J.Actor

	if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
		local FrostImbue = J.FrostImbue
		Buff.affect(ch, FrostImbue, Jm.f32(FrostImbue.DURATION * Jm.f32(0.3)))
	end

	local Mob = J.Mob
	local solid = J.Dungeon.level.solid
	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not solid[self.pos + i] then
			J.Freezing.affect(self.pos + i)
			if Class.isA(Actor.findChar(self.pos + i), Mob) then
				local HazardAssistTracker = J.Trap.HazardAssistTracker
				Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
			end
		end
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_ICECAP or 0

	self.plantClass = Icecap
end

return Icecap
