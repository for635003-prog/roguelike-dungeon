-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/CorrosionTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local CorrosionTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.CorrosionTrap", Trap)

function CorrosionTrap:init()
	Trap.init(self)
	self.color = Trap.GREY
	self.shape = Trap.GRILL
end

function CorrosionTrap:activate()
	local Actor = J.Actor
	local HazardAssistTracker = Trap.HazardAssistTracker

	local corrosiveGas = J.Blob.seed(self.pos, 80 + 5 * self:scalingDepth(), J.CorrosiveGas)
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS)

	corrosiveGas:setStrength(1 + self:scalingDepth() // 4)

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if Class.isA(Actor.findChar(self.pos + i), J.Mob) then
			J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end

	J.GameScene.add(corrosiveGas)
end

return CorrosionTrap
