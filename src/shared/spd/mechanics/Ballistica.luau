--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/mechanics/Ballistica.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The line a projectile or bolt flies along, on Dungeon.level and Actor.findChar (both read when
-- a Ballistica is made). The boxed Integer fields are numbers, null is nil.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local band = bit32.band

local Ballistica = Class.new("com.shatteredpixel.shatteredpixeldungeon.mechanics.Ballistica")

--parameters to specify the colliding cell
local STOP_TARGET = 1 --ballistica will stop at the target cell
local STOP_CHARS = 2 --ballistica will stop on first char hit
local STOP_SOLID = 4 --ballistica will stop on solid terrain
local IGNORE_SOFT_SOLID = 8 --ballistica will ignore soft solid terrain, such as doors and webs
Ballistica.STOP_TARGET = STOP_TARGET
Ballistica.STOP_CHARS = STOP_CHARS
Ballistica.STOP_SOLID = STOP_SOLID
Ballistica.IGNORE_SOFT_SOLID = IGNORE_SOFT_SOLID

Ballistica.PROJECTILE = bit32.bor(STOP_TARGET, STOP_CHARS, STOP_SOLID)

Ballistica.MAGIC_BOLT = bit32.bor(STOP_CHARS, STOP_SOLID)

Ballistica.WONT_STOP = 0

function Ballistica:init(from: number, to: number, params: number)
	--note that the path is the FULL path of the projectile, including tiles after collision.
	--make sure to generate a subPath for the common case of going source to collision.
	self.path = Class.make(J.ArrayList)
	-- sourcePos, collisionPos and collisionProperties start as null
	self.dist = 0

	self.sourcePos = from
	self.collisionProperties = params
	self:build(
		from,
		to,
		band(params, STOP_TARGET) > 0,
		band(params, STOP_CHARS) > 0,
		band(params, STOP_SOLID) > 0,
		band(params, IGNORE_SOFT_SOLID) > 0
	)

	if self.collisionPos ~= nil then
		self.dist = self.path:indexOf(self.collisionPos)
	elseif not self.path:isEmpty() then
		self.dist = self.path:size() - 1
		self.collisionPos = self.path:get(self.dist)
	else
		self.path:add(from)
		self.collisionPos = from
		self.dist = 0
	end
end

function Ballistica:build(
	from: number,
	to: number,
	stopTarget: boolean,
	stopChars: boolean,
	stopTerrain: boolean,
	ignoreSoftSolid: boolean
)
	local level = J.Dungeon.level
	local Actor = J.Actor
	local path = self.path

	local w = level:width()

	local x0 = math.fmod(from, w)
	local x1 = math.fmod(to, w)
	local y0 = Jm.idiv(from, w)
	local y1 = Jm.idiv(to, w)

	local dx = x1 - x0
	local dy = y1 - y0

	local stepX = if dx > 0 then 1 else -1
	local stepY = if dy > 0 then 1 else -1

	dx = math.abs(dx)
	dy = math.abs(dy)

	local stepA
	local stepB
	local dA
	local dB

	if dx > dy then
		stepA = stepX
		stepB = stepY * w
		dA = dx
		dB = dy
	else
		stepA = stepY * w
		stepB = stepX
		dA = dy
		dB = dx
	end

	local cell = from

	local err = dA // 2
	while level:insideMap(cell) do
		--if we're in solid terrain, and there's no char there, collide with the previous cell.
		-- we don't use solid here because we don't want to stop short of closed doors.
		if
			self.collisionPos == nil
			and stopTerrain
			and cell ~= self.sourcePos
			and not level.passable[cell]
			and not level.avoid[cell]
			and Actor.findChar(cell) == nil
		then
			self:collide(path:get(path:size() - 1))
		end

		path:add(cell)

		if self.collisionPos == nil and stopTerrain and cell ~= self.sourcePos and level.solid[cell] then
			-- selene: allow(empty_if)
			if ignoreSoftSolid and (level.passable[cell] or level.avoid[cell]) then
				--do nothing
			else
				self:collide(cell)
			end
		end
		if self.collisionPos == nil and cell ~= self.sourcePos and stopChars and Actor.findChar(cell) ~= nil then
			self:collide(cell)
		end
		if self.collisionPos == nil and cell == to and stopTarget then
			self:collide(cell)
		end

		cell += stepA

		err += dB
		if err >= dA then
			err = err - dA
			cell = cell + stepB
		end
	end
end

--we only want to record the first position collision occurs at.
function Ballistica:collide(cell: number)
	if self.collisionPos == nil then
		self.collisionPos = cell
	end
end

--returns a segment of the path from start to end, inclusive.
--if there is an error, returns an empty arraylist instead.
-- (A copy, where Java's subList is a view: every caller only reads it.)
function Ballistica:subPath(start: number, finish: number): any
	local path = self.path
	finish = math.min(finish, path:size() - 1)
	-- path.subList(start, end+1) throws on these
	if start < 0 or finish + 1 > path:size() or start > finish + 1 then
		J.ShatteredPixelDungeon.reportException(
			string.format("subList: fromIndex %d, toIndex %d, size %d", start, finish + 1, path:size())
		)
		return Class.make(J.ArrayList)
	end
	return path:subList(start, finish + 1)
end

return Ballistica
