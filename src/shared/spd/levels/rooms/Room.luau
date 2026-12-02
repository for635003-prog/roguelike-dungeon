-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/Room.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `distance` and `price` share their names with the Graph.Node methods, so the fields
-- are `_distance` and `_price` (docs/PORTING.md section 3); each getter and setter pair is one
-- method, node:distance() reading and node:distance(value) writing, as Graph calls them. The three
-- canConnect overloads do different things and subclasses override one at a time, so only
-- canConnect(Point) keeps the name: canConnect(int direction) is canConnectDirection and
-- canConnect(Room) is canConnectRoom (section 9). set(Room) and Rect's set(...) are one method,
-- told apart by a Room; setSize() and the protected setSize(minW, maxW, minH, maxH) are one, told
-- apart by the argument count; random() is random(1). The nested Door's set(Type) and Point's
-- set(...) are one method, told apart by a Door.Type. paint(Level) is abstract: every room defines
-- it.
--
-- Checked against the compiled original by tests/spec/rooms.spec.luau (tools/oracle/RoomsOracle.java
-- and the rooms mode of tools/oracle/levelgen).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local fmod, min = math.fmod, math.min

local Rect = J.Rect
local Room = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room", Rect)
Class.implements(Room, J.Graph.Node)
Class.implements(Room, J.Bundlable)

-- Room() and Room(Rect other)
function Room:init(other: any?)
	Rect.init(self, other)
	self.neigbours = Class.make(J.ArrayList)
	self.connected = Class.make(J.LinkedHashMap)

	self._distance = 0
	self._price = 1
end

-- set(Room other) moves the other room's neighbours and connections to this one; set(Rect) and
-- set(left, top, right, bottom) are Rect's.
function Room:set(left: any, top: number?, right: number?, bottom: number?): any
	if not Class.isA(left, Room) then
		return Rect.set(self, left, top, right, bottom)
	end
	local other = left
	Rect.set(self, other)
	for _, r in other.neigbours do
		self.neigbours:add(r)
		r.neigbours:remove(other)
		r.neigbours:add(self)
	end
	for r, d in other.connected do
		r.connected:remove(other)
		r.connected:put(self, d)
		self.connected:put(r, d)
	end
	return self
end

-- **** Spatial logic ****

--Note: when overriding these YOU MUST store any randomly decided values.
--With the same room and the same parameters these should always return
--the same value over multiple calls, even if there's some randomness initially.
function Room:minWidth(): number
	return -1
end
function Room:maxWidth(): number
	return -1
end

function Room:minHeight(): number
	return -1
end
function Room:maxHeight(): number
	return -1
end

-- setSize() and setSize(minW, maxW, minH, maxH)
function Room:setSize(minW: number?, maxW: number?, minH: number?, maxH: number?): boolean
	if minW == nil then
		return self:setSize(self:minWidth(), self:maxWidth(), self:minHeight(), self:maxHeight())
	end
	if
		minW < self:minWidth()
		or maxW > self:maxWidth()
		or minH < self:minHeight()
		or maxH > self:maxHeight()
		or minW > maxW
		or minH > maxH
	then
		return false
	else
		local Random = J.Random
		--subtract one because rooms are inclusive to their right and bottom sides
		self:resize(Random.NormalIntRange(minW, maxW) - 1, Random.NormalIntRange(minH, maxH) - 1)
		return true
	end
end

function Room:forceSize(w: number, h: number): boolean
	return self:setSize(w, w, h, h)
end

function Room:setSizeWithLimit(w: number, h: number): boolean
	if w < self:minWidth() or h < self:minHeight() then
		return false
	else
		self:setSize()

		if self:width() > w or self:height() > h then
			self:resize(min(self:width(), w) - 1, min(self:height(), h) - 1)
		end

		return true
	end
end

function Room:pointInside(from: any, n: number): any
	local step = Class.make(J.Point, from)
	if from.x == self.left then
		step:offset(n, 0)
	elseif from.x == self.right then
		step:offset(-n, 0)
	elseif from.y == self.top then
		step:offset(0, n)
	elseif from.y == self.bottom then
		step:offset(0, -n)
	end
	return step
end

--Width and height are increased by 1 because rooms are inclusive to their right and bottom sides
function Room:width(): number
	return Rect.width(self) + 1
end

function Room:height(): number
	return Rect.height(self) + 1
end

-- random() and random(m)
function Room:random(m: number?): any
	m = m or 1
	local Random = J.Random
	return Class.make(
		J.Point,
		Random.IntRange(self.left + m, self.right - m),
		Random.IntRange(self.top + m, self.bottom - m)
	)
end

--a point is only considered to be inside if it is within the 1 tile perimeter
function Room:inside(p: any): boolean
	return p.x > self.left and p.y > self.top and p.x < self.right and p.y < self.bottom
end

-- Draws Random.Int(2) for an odd right - left, then for an odd bottom - top (Rect's center draws
-- for even ones).
function Room:center(): any
	local Random = J.Random
	return Class.make(
		J.Point,
		Jm.idiv(self.left + self.right, 2) + (if fmod(self.right - self.left, 2) == 1 then Random.Int(2) else 0),
		Jm.idiv(self.top + self.bottom, 2) + (if fmod(self.bottom - self.top, 2) == 1 then Random.Int(2) else 0)
	)
end

-- **** Connection logic ****

Room.ALL = 0
Room.LEFT = 1
Room.TOP = 2
Room.RIGHT = 3
Room.BOTTOM = 4
local ALL, LEFT, TOP, RIGHT, BOTTOM = Room.ALL, Room.LEFT, Room.TOP, Room.RIGHT, Room.BOTTOM

function Room:minConnections(direction: number): number
	if direction == ALL then
		return 1
	else
		return 0
	end
end

function Room:curConnections(direction: number): number
	if direction == ALL then
		return self.connected:size()
	else
		local total = 0
		for r in self.connected do
			local i = self:intersect(r)
			if
				(direction == LEFT and i:width() == 0 and i.left == self.left)
				or (direction == TOP and i:height() == 0 and i.top == self.top)
				or (direction == RIGHT and i:width() == 0 and i.right == self.right)
				or (direction == BOTTOM and i:height() == 0 and i.bottom == self.bottom)
			then
				total += 1
			end
		end
		return total
	end
end

function Room:remConnections(direction: number): number
	if self:curConnections(ALL) >= self:maxConnections(ALL) then
		return 0
	else
		return self:maxConnections(direction) - self:curConnections(direction)
	end
end

function Room:maxConnections(direction: number): number
	if direction == ALL then
		return 16
	else
		return 4
	end
end

--only considers point-specific limits, not direction limits
-- canConnect(Point p)
function Room:canConnect(p: any): boolean
	--point must be along exactly one edge, no corners.
	return (p.x == self.left or p.x == self.right) ~= (p.y == self.top or p.y == self.bottom)
end

--only considers direction limits, not point-specific limits
-- canConnect(int direction)
function Room:canConnectDirection(direction: number): boolean
	return self:remConnections(direction) > 0
end

--considers both direction and point limits
-- canConnect(Room r)
function Room:canConnectRoom(r: any): boolean
	if self:isExit() and r:isEntrance() or self:isEntrance() and r:isExit() then
		--entrance and exit rooms cannot directly connect
		return false
	end

	local i = self:intersect(r)

	local foundPoint = false
	for _, p in i:getPoints() do
		if self:canConnect(p) and r:canConnect(p) then
			foundPoint = true
			break
		end
	end
	if not foundPoint then
		return false
	end

	if i:width() == 0 and i.left == self.left then
		return self:canConnectDirection(LEFT) and r:canConnectDirection(RIGHT)
	elseif i:height() == 0 and i.top == self.top then
		return self:canConnectDirection(TOP) and r:canConnectDirection(BOTTOM)
	elseif i:width() == 0 and i.right == self.right then
		return self:canConnectDirection(RIGHT) and r:canConnectDirection(LEFT)
	elseif i:height() == 0 and i.bottom == self.bottom then
		return self:canConnectDirection(BOTTOM) and r:canConnectDirection(TOP)
	else
		return false
	end
end

function Room:canMerge(_l: any, _other: any, _p: any, _mergeTerrain: number): boolean
	return false
end

--can be overridden for special merge logic between rooms
function Room:merge(l: any, _other: any, merge: any, mergeTerrain: number)
	J.Painter.fill(l, merge, mergeTerrain)
end

function Room:addNeigbour(other: any): boolean
	if self.neigbours:contains(other) then
		return true
	end

	local i = self:intersect(other)
	if (i:width() == 0 and i:height() >= 2) or (i:height() == 0 and i:width() >= 2) then
		self.neigbours:add(other)
		other.neigbours:add(self)
		return true
	end
	return false
end

function Room:connect(room: any): boolean
	if
		(self.neigbours:contains(room) or self:addNeigbour(room))
		and not self.connected:containsKey(room)
		and self:canConnectRoom(room)
		and room:canConnectRoom(self)
	then
		self.connected:put(room, nil)
		room.connected:put(self, nil)
		return true
	end
	return false
end

function Room:clearConnections()
	for _, r in self.neigbours do
		r.neigbours:remove(self)
	end
	self.neigbours:clear()
	for r in self.connected do
		r.connected:remove(self)
	end
	self.connected:clear()
end

function Room:isEntrance(): boolean
	return false
end

function Room:isExit(): boolean
	return false
end

-- **** Painter Logic ****

-- public abstract void paint(Level level);

-- the cells of the room, column by column, that pass a test
local function pointsWhere(self: any, test: (any) -> boolean): any
	local Point = J.Point
	local points = Class.make(J.ArrayList)
	for i = self.left, self.right do
		for j = self.top, self.bottom do
			local p = Class.make(Point, i, j)
			if test(p) then
				points:add(p)
			end
		end
	end
	return points
end

--whether or not a painter can make its own modifications to a specific point
function Room:canPlaceWater(_p: any): boolean
	return true
end

function Room:waterPlaceablePoints(): any
	return pointsWhere(self, function(p)
		return self:canPlaceWater(p)
	end)
end

--whether or not a painter can make place grass at a specific point
function Room:canPlaceGrass(_p: any): boolean
	return true
end

function Room:grassPlaceablePoints(): any
	return pointsWhere(self, function(p)
		return self:canPlaceGrass(p)
	end)
end

--whether or not a painter can place a trap at a specific point
function Room:canPlaceTrap(_p: any): boolean
	return true
end

function Room:trapPlaceablePoints(): any
	return pointsWhere(self, function(p)
		return self:canPlaceTrap(p)
	end)
end

--whether or not an item can be placed here (usually via randomDropCell)
function Room:canPlaceItem(p: any, _l: any): boolean
	return self:inside(p)
end

function Room:itemPlaceablePoints(l: any): any
	return pointsWhere(self, function(p)
		return self:canPlaceItem(p, l)
	end)
end

--whether or not a character can be placed here (usually via spawn, tele, or wander)
function Room:canPlaceCharacter(p: any, _l: any): boolean
	return self:inside(p)
end

function Room:charPlaceablePoints(l: any): any
	return pointsWhere(self, function(p)
		return self:canPlaceCharacter(p, l)
	end)
end

-- **** Graph.Node interface ****

-- distance() and distance(int value)
function Room:distance(value: number?): number?
	if value == nil then
		return self._distance
	end
	self._distance = value
	return nil
end

-- price() and price(int value)
function Room:price(value: number?): number?
	if value == nil then
		return self._price
	end
	self._price = value
	return nil
end

function Room:edges(): any
	local Type = Room.Door.Type
	local edges = Class.make(J.ArrayList)
	for r, d in self.connected do
		--for the purposes of path building, ignore all doors that are locked, blocked, or hidden
		if d.type == Type.EMPTY or d.type == Type.TUNNEL or d.type == Type.UNLOCKED or d.type == Type.REGULAR then
			edges:add(r)
		end
	end
	return edges
end

function Room:storeInBundle(bundle: any)
	bundle:put("left", self.left)
	bundle:put("top", self.top)
	bundle:put("right", self.right)
	bundle:put("bottom", self.bottom)
end

function Room:restoreFromBundle(bundle: any)
	self.left = bundle:getInt("left")
	self.top = bundle:getInt("top")
	self.right = bundle:getInt("right")
	self.bottom = bundle:getInt("bottom")
end

--FIXME currently connections and neighbours are not preserved on load
function Room:onLevelLoad(_level: any)
	--does nothing by default
end

-- ---------- Room.Door ----------

local Point = J.Point
local Door = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room$Door", Point)
Class.implements(Door, J.Bundlable)
Room.Door = Door

Door.Type = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.Room$Door$Type", {
	"EMPTY",
	"TUNNEL",
	"WATER",
	"REGULAR",
	"UNLOCKED",
	"HIDDEN",
	"BARRICADE",
	"LOCKED",
	"CRYSTAL",
	"WALL",
})

-- Door(), Door(Point p), Door(int x, int y)
function Door:init(x: any?, y: number?)
	Point.init(self, x, y)
	self.type = Door.Type.EMPTY

	self.typeLocked = false
end

function Door:lockTypeChanges(lock: boolean)
	self.typeLocked = lock
end

-- set(Type type) upgrades the type; set(x, y) and set(Point) are Point's.
function Door:set(x: any, y: number?): any
	if not Class.isA(x, Door.Type) then
		return Point.set(self, x, y)
	end
	local type = x
	if not self.typeLocked and type:compareTo(self.type) > 0 then
		self.type = type
	end
	return nil
end

function Door:storeInBundle(bundle: any)
	bundle:put("x", self.x)
	bundle:put("y", self.y)
	bundle:put("type", self.type)
	bundle:put("type_locked", self.typeLocked)
end

function Door:restoreFromBundle(bundle: any)
	self.x = bundle:getInt("x")
	self.y = bundle:getInt("y")
	self.type = bundle:getEnum("type", Door.Type)
	self.typeLocked = bundle:getBoolean("type_locked")
end

return Room
