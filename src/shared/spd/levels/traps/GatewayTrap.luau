-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/GatewayTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local GatewayTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GatewayTrap", Trap)

function GatewayTrap:init()
	Trap.init(self)
	self.color = Trap.TEAL
	self.shape = Trap.CROSSHAIR

	self.disarmedByActivation = false
	self.avoidsClosedSpaces = true

	self.telePos = -1
end

function GatewayTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Mob = J.Mob
	local Heap = J.Heap
	local PathFinder = J.PathFinder
	local ScrollOfTeleportation = J.ScrollOfTeleportation
	local HazardAssistTracker = Trap.HazardAssistTracker

	if self.telePos == -1 then
		for _, i in PathFinder.NEIGHBOURS9 do
			local ch = Actor.findChar(self.pos + i)
			if ch ~= nil then
				if ScrollOfTeleportation.teleportChar(ch) then
					if Class.isA(ch, Mob) and ch.state == ch.HUNTING then
						ch.state = ch.WANDERING
						J.Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
					end
					self.telePos = ch.pos
					break
				end
			end
			local heap = Dungeon.level.heaps:get(self.pos + i)
			if heap ~= nil and heap.type == Heap.Type.HEAP then
				local cell = Dungeon.level:randomRespawnCell(nil)
				local item = heap:pickUp()
				if cell ~= -1 then
					Dungeon.level:drop(item, cell)
					self.telePos = cell
					break
				end
			end
		end
	end

	if self.telePos ~= -1 then
		local telePos = self.telePos
		local telePositions = Class.make(J.ArrayList)
		for _, i in PathFinder.NEIGHBOURS8 do
			if Dungeon.level.passable[telePos + i] and Actor.findChar(telePos + i) == nil then
				telePositions:add(telePos + i)
			end
		end
		J.Random.shuffleList(telePositions)

		if Dungeon.level.passable[telePos] and Actor.findChar(telePos) == nil then
			telePositions:add(0, telePos)
		end

		local largeCharPositions = Class.make(J.ArrayList)
		for _, pos in telePositions do
			if Dungeon.level.openSpace[pos] then
				largeCharPositions:add(pos)
			end
		end

		for _, i in PathFinder.NEIGHBOURS9 do
			local ch = Actor.findChar(self.pos + i)
			if ch ~= nil and not Char.hasProp(ch, Char.Property.IMMOVABLE) then
				local newPos = -1
				if Char.hasProp(ch, Char.Property.LARGE) then
					if not largeCharPositions:isEmpty() then
						newPos = largeCharPositions:get(0)
					end
				else
					if not telePositions:isEmpty() then
						newPos = telePositions:get(0)
					end
				end

				if newPos ~= -1 then
					telePositions:remove(newPos)
					largeCharPositions:remove(newPos)

					if ScrollOfTeleportation.teleportToLocation(ch, newPos) then
						if Class.isA(ch, Mob) and ch.state == ch.HUNTING then
							ch.state = ch.WANDERING
						end
					end
				end
			end

			local heap = Dungeon.level.heaps:get(self.pos + i)
			if heap ~= nil and heap.type == Heap.Type.HEAP then
				local item = heap:pickUp()
				Dungeon.level:drop(item, telePos)
				if Class.isA(item, J.Honeypot.ShatteredPot) then
					item:movePot(self.pos, telePos)
				end
				J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
				local Speck = J.Speck
				J.CellEmitter.get(self.pos):burst(Speck.factory(Speck.LIGHT), 4)
			end
		end
	end
end

local TELE_POS = "tele_pos"

function GatewayTrap:storeInBundle(bundle: any)
	Trap.storeInBundle(self, bundle)
	bundle:put(TELE_POS, self.telePos)
end

function GatewayTrap:restoreFromBundle(bundle: any)
	Trap.restoreFromBundle(self, bundle)
	self.telePos = bundle:getInt(TELE_POS)
end

return GatewayTrap
