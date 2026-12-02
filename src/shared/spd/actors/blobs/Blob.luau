-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Blob.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static seed(cell, amount, type[, level]) keeps the name; the instance seed(level, cell,
-- amount), which it calls and which GooWarn, Web and VaultFlameTraps override, is `seed_`
-- (docs/PORTING.md section 9). `cur` and `off` are JArrays of the level's cell count.
--
-- The loops over `area` read its edges on every pass, as the original's `for` conditions do:
-- evolve() grows the area while it walks it, and the walk goes on into what it grew.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Actor = J.Actor
local Blob = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blob", Actor)

function Blob:init()
	Actor.init(self)
	self._actPriority = Actor.BLOB_PRIO

	self.volume = 0

	self.cur = nil :: any
	self.off = nil :: any

	self.emitter = nil :: any

	self.area = Class.make(J.Rect)

	self.alwaysVisible = false

	self.cellsToFlagUpdate = Class.make(J.ArrayList)
end

local CUR = "cur"
local START = "start"
local LENGTH = "length"

-- private int[] trim(int start, int end)
local function trim(self: any, start: number, end_: number): any
	local len = end_ - start
	local copy = JArray.new(len, 0)
	JArray.copy(self.cur, start, copy, 0, len)
	return copy
end

function Blob:storeInBundle(bundle: any)
	Actor.storeInBundle(self, bundle)

	if self.volume > 0 then
		local length = J.Dungeon.level:length()
		local cur = self.cur

		local start = 0
		while start < length do
			if cur[start] > 0 then
				break
			end
			start += 1
		end
		local end_ = length - 1
		while end_ > start do
			if cur[end_] > 0 then
				break
			end
			end_ -= 1
		end

		bundle:put(START, start)
		bundle:put(LENGTH, cur.length)
		bundle:put(CUR, trim(self, start, end_ + 1))
	end
end

function Blob:restoreFromBundle(bundle: any)
	Actor.restoreFromBundle(self, bundle)

	if bundle:contains(CUR) then
		self.cur = JArray.new(bundle:getInt(LENGTH), 0)
		self.off = JArray.new(self.cur.length, 0)

		local data = bundle:getIntArray(CUR)
		local start = bundle:getInt(START)
		for i = 0, data.length - 1 do
			self.cur[i + start] = data[i]
			self.volume += data[i]
		end
	end
end

function Blob:act(): boolean
	self:spend(Actor.TICK)

	if self.volume > 0 then
		if self.area:isEmpty() then
			self:setupArea()
		end

		self.volume = 0

		self:evolve()
		local tmp = self.off
		self.off = self.cur
		self.cur = tmp

		local level = J.Dungeon.level
		for _, i in self.cellsToFlagUpdate do
			level:updateCellFlags(i)
		end
		self.cellsToFlagUpdate:clear()
	else
		if not self.area:isEmpty() then
			self.area:setEmpty()
			--clear any values remaining in off
			JArray.copy(self.cur, 0, self.off, 0, self.cur.length)
		end
	end

	return true
end

function Blob:setupArea()
	local width = J.Dungeon.level:width()
	local cur = self.cur
	for cell = 0, cur.length - 1 do
		if cur[cell] ~= 0 then
			self.area:union(cell % width, cell // width)
		end
	end
end

function Blob:use(emitter: any)
	self.emitter = emitter
end

function Blob:evolve()
	local level = J.Dungeon.level
	local blocking = level.solid
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local cell
	local i = area.top - 1
	while i <= area.bottom do
		local j = area.left - 1
		while j <= area.right do
			cell = j + i * width
			if level:insideMap(cell) then
				if not blocking[cell] then
					local count = 1
					local sum = cur[cell]

					if j > area.left and not blocking[cell - 1] then
						sum += cur[cell - 1]
						count += 1
					end
					if j < area.right and not blocking[cell + 1] then
						sum += cur[cell + 1]
						count += 1
					end
					if i > area.top and not blocking[cell - width] then
						sum += cur[cell - width]
						count += 1
					end
					if i < area.bottom and not blocking[cell + width] then
						sum += cur[cell + width]
						count += 1
					end

					local value = if sum >= count then (sum // count) - 1 else 0
					off[cell] = value

					if value > 0 then
						if i < area.top then
							area.top = i
						elseif i >= area.bottom then
							area.bottom = i + 1
						end
						if j < area.left then
							area.left = j
						elseif j >= area.right then
							area.right = j + 1
						end
					end

					self.volume += value
				else
					off[cell] = 0
				end
			end
			j += 1
		end
		i += 1
	end
end

-- the instance seed(Level level, int cell, int amount)
function Blob:seed_(level: any, cell: number, amount: number)
	if self.cur == nil then
		self.cur = JArray.new(level:length(), 0)
	end
	if self.off == nil then
		self.off = JArray.new(self.cur.length, 0)
	end

	self.cur[cell] += amount
	self.volume += amount

	self.area:union(cell % level:width(), cell // level:width())
end

function Blob:clear(cell: number)
	if self.volume == 0 then
		return
	end
	self.volume -= self.cur[cell]
	self.cur[cell] = 0
end

function Blob:fullyClear()
	local length = J.Dungeon.level:length()
	self.volume = 0
	self.area:setEmpty()
	self.cur = JArray.new(length, 0)
	self.off = JArray.new(length, 0)
end

function Blob:onBuildFlagMaps(_l: any)
	--do nothing by default, only some blobs affect flags
end

function Blob:onUpdateCellFlags(_l: any, _cell: number)
	--applies terrain flags to just one cell (e.g. right after terrain changes)
end

--some blobs have an associated landmark entry, which is added when the hero sees them
--blobs may also remove this landmark in some cases, such as when they expire or are consumed
function Blob:landmark(): any
	return nil
end

function Blob:tileDesc(): string?
	return nil
end

-- the static seed(int cell, int amount, Class<T> type) and seed(cell, amount, type, Level level);
-- the first seeds on Dungeon.level
function Blob.seed(cell: number, amount: number, type: any, level: any?): any
	if level == nil then
		level = J.Dungeon.level
	end
	local onLevel: any = level

	local gas = onLevel.blobs:get(type)

	if gas == nil then
		gas = J.Reflection.newInstance(type)
		--this ensures that gasses do not get an 'extra turn' if they are added by a mob or buff
		if gas ~= nil and Actor.curActorPriority() < gas:actPriority() then
			gas:spend(1)
		end
	end

	if gas ~= nil then
		onLevel.blobs:put(type, gas)
		gas:seed_(onLevel, cell, amount)
	end

	return gas
end

function Blob.volumeAt(cell: number, type: any): number
	local gas = J.Dungeon.level.blobs:get(type)
	if gas == nil or gas.volume == 0 then
		return 0
	else
		return gas.cur[cell]
	end
end

return Blob
