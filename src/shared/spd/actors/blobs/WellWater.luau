-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/WellWater.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local WellWater = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.WellWater", Blob)

function WellWater:init()
	Blob.init(self)
	self.alwaysVisible = true
end

function WellWater:evolve()
	local cell
	local level = J.Dungeon.level
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.top - 1
	while i <= area.bottom do
		local j = area.left - 1
		while j <= area.right do
			cell = j + i * width
			if level:insideMap(cell) then
				off[cell] = cur[cell]
				self.volume += off[cell]
			end
			j += 1
		end
		i += 1
	end
end

function WellWater:affect(pos: number): boolean
	local Dungeon = J.Dungeon
	local heap

	if pos == Dungeon.hero.pos and self:affectHero(Dungeon.hero) then
		self:clear(pos)
		return true
	else
		heap = Dungeon.level.heaps:get(pos)
		if heap ~= nil then
			local oldItem = heap:peek()
			local newItem = self:affectItem(oldItem, pos)

			if newItem ~= nil then
				-- the original's empty branch: the item was changed where it lies
				-- selene: allow(empty_if)
				if newItem == oldItem then
				elseif oldItem:quantity() > 1 then
					oldItem:quantity(oldItem:quantity() - 1)
					heap:drop(newItem)
				else
					heap:replace(oldItem, newItem)
				end

				heap.sprite:link()
				self:clear(pos)

				return true
			else
				local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
				local newPlace
				repeat
					newPlace = pos + NEIGHBOURS8[J.Random.Int(8)]
				until not (not Dungeon.level.passable[newPlace] and not Dungeon.level.avoid[newPlace])
				Dungeon.level:drop(heap:pickUp(), newPlace).sprite:drop(pos)

				return false
			end
		else
			return false
		end
	end
end

-- protected abstract boolean affectHero(Hero hero)
function WellWater:affectHero(_hero: any): boolean
	error("abstract method WellWater.affectHero called on " .. tostring(Class.of(self)), 2)
end

-- protected abstract Item affectItem(Item item, int pos)
function WellWater:affectItem(_item: any, _pos: number): any
	error("abstract method WellWater.affectItem called on " .. tostring(Class.of(self)), 2)
end

function WellWater.affectCell(cell: number)
	local Dungeon = J.Dungeon
	local waters = { J.WaterOfHealth, J.WaterOfAwareness }

	for _, waterClass in waters do
		local water = Dungeon.level.blobs:get(waterClass)
		if water ~= nil and water.volume > 0 and water.cur[cell] > 0 and water:affect(cell) then
			J.Level.set(cell, J.Terrain.EMPTY_WELL)
			J.GameScene.updateMap(cell)

			if water:landmark() ~= nil then
				local Notes = J.Notes
				if water.volume <= 0 then
					Notes.remove(water:landmark())
				else
					local removing = true
					for i = 0, water.cur.length - 1 do
						if water.cur[i] > 0 and Dungeon.level.visited[i] then
							removing = false
							break
						end
					end
					if removing then
						Notes.remove(water:landmark())
					end
				end
			end

			return
		end
	end
end

return WellWater
