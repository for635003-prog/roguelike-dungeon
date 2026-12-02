-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/TeleportationTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local TeleportationTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.TeleportationTrap", Trap)

function TeleportationTrap:init()
	Trap.init(self)
	self.color = Trap.TEAL
	self.shape = Trap.DOTS
end

function TeleportationTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Mob = J.Mob
	local HazardAssistTracker = Trap.HazardAssistTracker

	for _, i in J.PathFinder.NEIGHBOURS9 do
		local ch = Actor.findChar(self.pos + i)
		if ch ~= nil then
			if J.ScrollOfTeleportation.teleportChar(ch) then
				if Class.isA(ch, Mob) and ch.state == ch.HUNTING then
					ch.state = ch.WANDERING
					J.Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
				end
			end
		end
		local heap = Dungeon.level.heaps:get(self.pos + i)
		if heap ~= nil and heap.type == J.Heap.Type.HEAP then
			local cell = Dungeon.level:randomRespawnCell(nil)
			local item = heap:pickUp()
			if cell ~= -1 then
				Dungeon.level:drop(item, cell)
				if Class.isA(item, J.Honeypot.ShatteredPot) then
					item:movePot(self.pos, cell)
				end
				J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
				local Speck = J.Speck
				J.CellEmitter.get(self.pos):burst(Speck.factory(Speck.LIGHT), 4)
			end
		end
	end
end

return TeleportationTrap
