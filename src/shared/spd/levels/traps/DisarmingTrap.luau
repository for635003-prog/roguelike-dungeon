-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/DisarmingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Belongings' field `weapon` is `_weapon` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local DisarmingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.DisarmingTrap", Trap)

function DisarmingTrap:init()
	Trap.init(self)
	self.color = Trap.RED
	self.shape = Trap.LARGE_DOT
end

function DisarmingTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local Heap = J.Heap
	local GameScene = J.GameScene
	local Sample = J.Sample
	local Speck = J.Speck
	local CellEmitter = J.CellEmitter
	local pos = self.pos

	local heap = Dungeon.level.heaps:get(pos)

	if heap ~= nil and heap.type == Heap.Type.HEAP then
		local cell
		repeat
			cell = Dungeon.level:randomRespawnCell(nil)
		until not (
				cell ~= -1
				and Dungeon.level.heaps:get(pos) ~= nil
				and Dungeon.level.heaps:get(pos).type ~= Heap.Type.HEAP
			)

		if cell ~= -1 then
			local item = heap:pickUp()
			local dropped = Dungeon.level:drop(item, cell)
			dropped.seen = true
			if Class.isA(item, J.Honeypot.ShatteredPot) then
				item:movePot(pos, cell)
			end
			for _, i in PathFinder.NEIGHBOURS9 do
				Dungeon.level.visited[cell + i] = true
			end
			GameScene.updateFog()

			Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
			CellEmitter.get(pos):burst(Speck.factory(Speck.LIGHT), 4)
		end
	end

	if Class.isA(Actor.findChar(pos), J.Statue) then
		Actor.findChar(pos):die(self)
		Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
		CellEmitter.get(pos):burst(Speck.factory(Speck.LIGHT), 4)
	end

	if Dungeon.hero.pos == pos and not Dungeon.hero.flying then
		local hero = Dungeon.hero
		local weapon = hero.belongings._weapon

		if weapon ~= nil and not weapon.cursed then
			local cell
			local tries = 50
			repeat
				cell = Dungeon.level:randomRespawnCell(nil)
				local spent = tries < 0
				tries -= 1
				if spent and cell ~= -1 then
					break
				end
				PathFinder.buildDistanceMap(pos, Dungeon.level.passable)
			until not (cell == -1 or PathFinder.distance[cell] < 10 or PathFinder.distance[cell] > 20)

			if tries < 0 then
				return
			end

			hero.belongings._weapon = nil
			Dungeon.quickslot:clearItem(weapon)
			J.Item.updateQuickslot()

			Dungeon.level:drop(weapon, cell).seen = true
			for _, i in PathFinder.NEIGHBOURS9 do
				Dungeon.level.mapped[cell + i] = true
			end
			GameScene.updateFog(cell, 1)

			J.GLog.w(J.Messages.get(self, "disarm"))

			Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
			CellEmitter.get(pos):burst(Speck.factory(Speck.LIGHT), 4)
		end
	end
end

return DisarmingTrap
