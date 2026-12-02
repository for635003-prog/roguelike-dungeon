-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/TrapsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static levelTraps names trap classes, so it is made on first use by the local
-- levelTraps() instead of at load (docs/PORTING.md section 3). Checked against the compiled original
-- by tests/spec/rooms.spec.luau and tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local TrapsRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.TrapsRoom", SpecialRoom)

--size is a bit limited to prevent too many or too few traps
function TrapsRoom:minWidth(): number
	return 6
end

function TrapsRoom:maxWidth(): number
	return 8
end

function TrapsRoom:minHeight(): number
	return 6
end

function TrapsRoom:maxHeight(): number
	return 8
end

local levelTrapsTable: { { any } }? = nil

-- private static Class<? extends Trap>[][] levelTraps, indexed by Dungeon.depth/5 (0-based)
local function levelTraps(): { { any } }
	if levelTrapsTable == nil then
		levelTrapsTable = {
			--sewers
			{ J.GrippingTrap, J.TeleportationTrap, J.FlockTrap },
			--prison
			{ J.PoisonDartTrap, J.GrippingTrap, J.ExplosiveTrap },
			--caves
			{ J.PoisonDartTrap, J.FlashingTrap, J.ExplosiveTrap },
			--city
			{ J.WarpingTrap, J.FlashingTrap, J.DisintegrationTrap },
			--halls, muahahahaha
			{ J.GrimTrap },
		}
	end
	return levelTrapsTable :: any
end

local function prize(level: any): any
	local Random, Generator, Dungeon = J.Random, J.Generator, J.Dungeon

	local item

	--67% chance for prize item
	if Random.Int(3) ~= 0 then
		item = level:findPrizeItem()
		if item ~= nil then
			return item
		end
	end

	--1 floor set higher in probability, never cursed
	if Random.Int(2) == 0 then
		item = Generator.randomWeapon(Dungeon.depth // 5 + 1)
		if item:hasCurseEnchant() then
			item:enchant(nil)
		end
	else
		item = Generator.randomArmor(Dungeon.depth // 5 + 1)
		if item:hasCurseGlyph() then
			item:inscribe(nil)
		end
	end
	item.cursed = false
	item.cursedKnown = true

	--33% chance for an extra update.
	if Random.Int(3) == 0 then
		item:upgrade()
	end

	return item
end

function TrapsRoom:paint(level: any)
	local Painter, Terrain, Random, Dungeon = J.Painter, J.Terrain, J.Random, J.Dungeon

	Painter.fill(level, self, Terrain.WALL)

	local trapClass
	local r = Random.Int(4)
	if r == 0 then
		trapClass = nil
	else
		trapClass = Random.oneOf(table.unpack(levelTraps()[Dungeon.depth // 5 + 1]))
	end

	if trapClass == nil then
		Painter.fill(level, self, 1, Terrain.CHASM)
	else
		Painter.fill(level, self, 1, Terrain.TRAP)
	end

	local door = self:entrance()
	door:set(J.Room.Door.Type.REGULAR)

	local lastRow = if level.map[self.left + 1 + (self.top + 1) * level:width()] == Terrain.CHASM
		then Terrain.CHASM
		else Terrain.EMPTY

	local x = -1
	local y = -1
	if door.x == self.left then
		x = self.right - 1
		y = self.top + self:height() // 2
		Painter.fill(level, x, self.top + 1, 1, self:height() - 2, lastRow)
	elseif door.x == self.right then
		x = self.left + 1
		y = self.top + self:height() // 2
		Painter.fill(level, x, self.top + 1, 1, self:height() - 2, lastRow)
	elseif door.y == self.top then
		x = self.left + self:width() // 2
		y = self.bottom - 1
		Painter.fill(level, self.left + 1, y, self:width() - 2, 1, lastRow)
	elseif door.y == self.bottom then
		x = self.left + self:width() // 2
		y = self.top + 1
		Painter.fill(level, self.left + 1, y, self:width() - 2, 1, lastRow)
	end

	for _, p in self:getPoints() do
		local cell = level:pointToCell(p)
		if level.map[cell] == Terrain.TRAP then
			level:setTrap(J.Reflection.newInstance(trapClass):reveal(), cell)
		end
	end

	local pos = x + y * level:width()
	if Random.Int(3) == 0 then
		if lastRow == Terrain.CHASM then
			Painter.set(level, pos, Terrain.EMPTY)
		end
		level:drop(prize(level), pos).type = J.Heap.Type.CHEST
	else
		Painter.set(level, pos, Terrain.PEDESTAL)
		level:drop(prize(level), pos).type = J.Heap.Type.CHEST
	end

	level:addItemToSpawn(Class.make(J.PotionOfLevitation))
end

return TrapsRoom
