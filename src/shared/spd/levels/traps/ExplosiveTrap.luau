-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/ExplosiveTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local ExplosiveTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.ExplosiveTrap", Trap)

function ExplosiveTrap:init()
	Trap.init(self)
	self.color = Trap.ORANGE
	self.shape = Trap.DIAMOND
end

function ExplosiveTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local HazardAssistTracker = Trap.HazardAssistTracker

	for _, i in J.PathFinder.NEIGHBOURS9 do
		if Class.isA(Actor.findChar(self.pos + i), J.Mob) then
			J.Buff.prolong(Actor.findChar(self.pos + i), HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end

	local Bomb = J.Bomb
	Class.make(Bomb):explode(self.pos)
	if self.reclaimed and not Dungeon.hero:isAlive() then
		J.Badges.validateDeathFromFriendlyMagic()
	end
end

return ExplosiveTrap
