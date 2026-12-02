-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/AlarmTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local AlarmTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.AlarmTrap", Trap)

function AlarmTrap:init()
	Trap.init(self)
	self.color = Trap.RED
	self.shape = Trap.DOTS
end

function AlarmTrap:activate()
	local Dungeon = J.Dungeon

	for _, mob in Dungeon.level.mobs do
		mob:beckon(self.pos)
	end

	if Dungeon.level.heroFOV[self.pos] then
		J.GLog.w(J.Messages.get(self, "alarm"))
		local Speck = J.Speck
		J.CellEmitter.center(self.pos):start(Speck.factory(Speck.SCREAM), J.Jm.f32(0.3), 3)
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.ALERT)
end

return AlarmTrap
