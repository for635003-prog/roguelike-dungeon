-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/ShockingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local ShockingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.ShockingTrap", Trap)

function ShockingTrap:init()
	Trap.init(self)
	self.color = Trap.YELLOW
	self.shape = Trap.DOTS
end

function ShockingTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local HazardAssistTracker = Trap.HazardAssistTracker

	if Dungeon.level.heroFOV[self.pos] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[self.pos + i] then
			J.GameScene.add(J.Blob.seed(self.pos + i, 10, J.Electricity))
		end
		if Class.isA(Actor.findChar(self.pos + i), J.Mob) then
			J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end
end

return ShockingTrap
