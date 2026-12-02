-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/ImpShopRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(Mob) is the level's mobs.add while no scene is up. Checked against the compiled original by
-- tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ShopRoom = J.ShopRoom
--shops probably shouldn't extend special room, because of cases like this.
local ImpShopRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.ImpShopRoom", ShopRoom)

function ImpShopRoom:init()
	ShopRoom.init(self)
	self.impSpawned = false
end

--force a certain size here to guarantee enough room for 48 items, and the same center space
function ImpShopRoom:minWidth(): number
	return 9
end

function ImpShopRoom:minHeight(): number
	return 9
end

function ImpShopRoom:maxWidth(): number
	return 9
end

function ImpShopRoom:maxHeight(): number
	return 9
end

function ImpShopRoom:maxConnections(_direction: number): number
	return 2
end

function ImpShopRoom:paint(_level: any)
	--this room isn't actually filled in until the city boss is defeated, at the earliest
	--but we want to decide the items as part of levelgen
	if self.itemsToSpawn == nil then
		self.itemsToSpawn = ShopRoom.generateItems()
	end
end

function ImpShopRoom:placeShopkeeper(level: any)
	local pos = level:pointToCell(self:center())

	for _, p in self:getPoints() do
		if level.map[level:pointToCell(p)] == J.Terrain.PEDESTAL then
			pos = level:pointToCell(p)
			break
		end
	end

	local shopkeeper = Class.make(J.ImpShopkeeper)
	shopkeeper.pos = pos
	if Class.isA(J.ShatteredPixelDungeon.scene(), J.GameScene) then
		J.GameScene.add(shopkeeper)
	else
		level.mobs:add(shopkeeper)
	end
end

--fix for connections not being bundled normally
function ImpShopRoom:entrance(): any
	return if self.connected:isEmpty()
		then Class.make(J.Room.Door, (self.left + self.right) // 2 + 1, self.bottom - 1)
		else ShopRoom.entrance(self)
end

function ImpShopRoom:spawnShop(level: any)
	self.impSpawned = true
	self:placeShopkeeper(level)
	self:placeItems(level)
end

function ImpShopRoom:placeItems(level: any)
	local existing = Class.make(J.ArrayList)

	--check if there are existing items and remove them
	for _, h in level.heaps:valueList() do
		if self:inside(level:cellToPoint(h.pos)) then
			existing:addAll(h.items)
			level.heaps:remove(h.pos)
			if h.sprite ~= nil then
				h.sprite:kill()
			end
		end
	end

	ShopRoom.placeItems(self, level)

	--place any existing items below the room
	if not existing:isEmpty() then
		local pos = level:pointToCell(Class.make(J.Point, self.left + 2, self.bottom + 2))
		for _, i in existing do
			level:drop(i, pos + J.Random.Int(5))
		end
	end
end

function ImpShopRoom:shopSpawned(): boolean
	return self.impSpawned
end

local IMP = "imp_spawned"
local ITEMS = "items"

function ImpShopRoom:storeInBundle(bundle: any)
	ShopRoom.storeInBundle(self, bundle)
	bundle:put(IMP, self.impSpawned)
	if self.itemsToSpawn ~= nil then
		bundle:put(ITEMS, self.itemsToSpawn)
	end
end

function ImpShopRoom:restoreFromBundle(bundle: any)
	ShopRoom.restoreFromBundle(self, bundle)
	self.impSpawned = bundle:getBoolean(IMP)
	if bundle:contains(ITEMS) then
		self.itemsToSpawn = Class.make(J.ArrayList, bundle:getCollection(ITEMS))
	end
end

function ImpShopRoom:onLevelLoad(level: any)
	ShopRoom.onLevelLoad(self, level)

	local Imp = J.Imp
	if Imp.Quest.isCompleted() and Imp.Quest.earnedShop() and not self.impSpawned then
		self:spawnShop(level)
	end
end

return ImpShopRoom
