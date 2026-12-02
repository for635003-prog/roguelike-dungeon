-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/ConfusionTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local ConfusionTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.ConfusionTrap", Trap)

function ConfusionTrap:init()
	Trap.init(self)
	self.color = Trap.TEAL
	self.shape = Trap.GRILL
end

function ConfusionTrap:activate()
	local Actor = J.Actor
	local Mob = J.Mob
	local HazardAssistTracker = Trap.HazardAssistTracker

	J.GameScene.add(J.Blob.seed(self.pos, 300 + 20 * self:scalingDepth(), J.ConfusionGas))
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if Class.isA(Actor.findChar(self.pos + i), Mob) then
			J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end
end

return ConfusionTrap
