-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/BurningTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local BurningTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.BurningTrap", Trap)

function BurningTrap:init()
	Trap.init(self)
	self.color = Trap.ORANGE
	self.shape = Trap.DOTS
end

function BurningTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local HazardAssistTracker = Trap.HazardAssistTracker

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[self.pos + i] then
			J.GameScene.add(J.Blob.seed(self.pos + i, 2, J.Fire))
			J.CellEmitter.get(self.pos + i):burst(J.FlameParticle.FACTORY, 5)
			if Class.isA(Actor.findChar(self.pos + i), J.Mob) then
				J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
			end
		end
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
end

return BurningTrap
