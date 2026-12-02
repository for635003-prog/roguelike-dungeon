-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/WeakeningTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trap = J.Trap
local WeakeningTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.WeakeningTrap", Trap)

function WeakeningTrap:init()
	Trap.init(self)
	self.color = Trap.GREEN
	self.shape = Trap.WAVES
end

function WeakeningTrap:activate()
	local Dungeon = J.Dungeon
	local Char = J.Char
	local Buff = J.Buff
	local Weakness = J.Weakness

	if Dungeon.level.heroFOV[self.pos] then
		J.CellEmitter.get(self.pos):burst(J.ShadowParticle.UP, 5)
	end

	local ch = J.Actor.findChar(self.pos)
	if ch ~= nil then
		if ch:properties():contains(Char.Property.BOSS) or ch:properties():contains(Char.Property.MINIBOSS) then
			Buff.prolong(ch, Weakness, f32(Weakness.DURATION / 2))
		end
		Buff.prolong(ch, Weakness, f32(Weakness.DURATION * 3))
		if Class.isA(ch, J.Mob) then
			local HazardAssistTracker = Trap.HazardAssistTracker
			Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end
end

return WeakeningTrap
