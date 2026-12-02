-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Blindweed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Blindweed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Blindweed", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Blindweed$Seed", Plant.Seed)
Blindweed.Seed = Seed

function Blindweed:init()
	Plant.init(self)
	self.image = 11
	self.seedClass = Seed
end

function Blindweed:activate(ch: any)
	local Dungeon = J.Dungeon
	local Buff = J.Buff

	if ch ~= nil then
		if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
			local Invisibility = J.Invisibility
			Buff.affect(ch, Invisibility, Jm.f32(Invisibility.DURATION / 2))
		else
			local Blindness, Cripple = J.Blindness, J.Cripple
			Buff.prolong(ch, Blindness, Blindness.DURATION)
			Buff.prolong(ch, Cripple, Cripple.DURATION)
			if Class.isA(ch, J.Mob) then
				local HazardAssistTracker = J.Trap.HazardAssistTracker
				Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
				if ch.state == ch.HUNTING then
					ch.state = ch.WANDERING
				end
				ch:beckon(Dungeon.level:randomDestination(ch))
			end
		end
	end

	if Dungeon.level.heroFOV[self.pos] then
		local Speck = J.Speck
		J.CellEmitter.get(self.pos):burst(Speck.factory(Speck.LIGHT), 4)
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_BLINDWEED or 0

	self.plantClass = Blindweed
end

return Blindweed
