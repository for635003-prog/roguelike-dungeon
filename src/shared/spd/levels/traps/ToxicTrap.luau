-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/ToxicTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local ToxicTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.ToxicTrap", Trap)

function ToxicTrap:init()
	Trap.init(self)
	self.color = Trap.GREEN
	self.shape = Trap.GRILL
end

function ToxicTrap:activate()
	local Actor = J.Actor
	local HazardAssistTracker = Trap.HazardAssistTracker

	J.GameScene.add(J.Blob.seed(self.pos, 300 + 20 * self:scalingDepth(), J.ToxicGas))
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if Class.isA(Actor.findChar(self.pos + i), J.Mob) then
			J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end
end

return ToxicTrap
