-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/ChillingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local ChillingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.ChillingTrap", Trap)

function ChillingTrap:init()
	Trap.init(self)
	self.color = Trap.WHITE
	self.shape = Trap.DOTS
end

function ChillingTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Mob = J.Mob
	local HazardAssistTracker = Trap.HazardAssistTracker

	if Dungeon.level.heroFOV[self.pos] then
		J.Splash.at(self.pos, 0xFFB2D6FF, 5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[self.pos + i] then
			J.GameScene.add(J.Blob.seed(self.pos + i, 10, J.Freezing))
			if Class.isA(Actor.findChar(self.pos + i), Mob) then
				J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
			end
		end
	end
end

return ChillingTrap
