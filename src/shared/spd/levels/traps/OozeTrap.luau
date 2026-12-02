-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/OozeTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local OozeTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.OozeTrap", Trap)

function OozeTrap:init()
	Trap.init(self)
	self.color = Trap.GREEN
	self.shape = Trap.DOTS
end

function OozeTrap:activate()
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local Ooze = J.Ooze
	local HazardAssistTracker = Trap.HazardAssistTracker

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[self.pos + i] then
			J.Splash.at(self.pos + i, 0x000000, 5)
			local ch = J.Actor.findChar(self.pos + i)
			if ch ~= nil and not ch.flying then
				Buff.affect(ch, Ooze):set(Ooze.DURATION)
				if Class.isA(ch, J.Mob) then
					Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
				end
			end
		end
	end
end

return OozeTrap
