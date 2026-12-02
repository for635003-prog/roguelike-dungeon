-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/features/LevelTransition.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The three constructors are one init: none (for bundling), (level, cell, type) with the default
-- destination of the type, and (level, cell, type, destDepth, destBranch, destType), told apart by
-- destDepth, an int that Java never passes as null. inside(Point p) and inside(int cell) are one
-- method, told apart by a number. Checked against the compiled original by
-- tests/spec/level_core.spec.luau (tools/oracle/LevelCoreOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Rect = J.Rect
local LevelTransition = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition", Rect)
Class.implements(LevelTransition, J.Bundlable)

LevelTransition.Type = J.JEnum.new(
	"com.shatteredpixel.shatteredpixeldungeon.levels.features.LevelTransition$Type",
	{ "SURFACE", "REGULAR_ENTRANCE", "REGULAR_EXIT", "BRANCH_ENTRANCE", "BRANCH_EXIT" }
)
local Type = LevelTransition.Type

function LevelTransition:init(
	level: any?,
	cell: number?,
	typ: any?,
	destDepth: number?,
	destBranch: number?,
	destType: any?
)
	Rect.init(self)
	self.type = nil :: any
	self.destDepth = 0
	self.destBranch = 0
	self.destType = nil :: any

	self.centerCell = 0

	--for bundling
	if level == nil then
		return
	end

	self.centerCell = cell
	local p = level:cellToPoint(cell)
	self:set(p.x, p.y, p.x, p.y)
	self.type = typ
	if destDepth ~= nil then
		self.destDepth = destDepth
		self.destBranch = destBranch
		self.destType = destType
		return
	end

	--gives default values for common transition types
	local Dungeon = J.Dungeon
	if typ == Type.REGULAR_EXIT then
		self.destDepth = Dungeon.depth + 1
		self.destBranch = Dungeon.branch
		self.destType = Type.REGULAR_ENTRANCE
	elseif typ == Type.SURFACE then
		self.destDepth = 0
		self.destBranch = 0
		self.destType = nil
	else -- REGULAR_ENTRANCE, and the default
		self.destDepth = Dungeon.depth - 1
		self.destBranch = Dungeon.branch
		self.destType = Type.REGULAR_EXIT
	end
end

--note that the center cell isn't always the actual center.
-- It is important when game logic needs to pick a specific cell for some action
-- e.g. where to place the hero
function LevelTransition:cell(): number
	return self.centerCell
end

--Transitions are inclusive to their right and bottom sides
function LevelTransition:width(): number
	return Rect.width(self) + 1
end

function LevelTransition:height(): number
	return Rect.height(self) + 1
end

-- inside(Point p) and inside(int cell)
function LevelTransition:inside(p: any): boolean
	if type(p) == "number" then
		local cell = p
		return self:inside(Class.make(J.Point, J.Dungeon.level:cellToPoint(cell)))
	end
	return p.x >= self.left and p.x <= self.right and p.y >= self.top and p.y <= self.bottom
end

function LevelTransition:center(): any
	local Random = J.Random
	return Class.make(
		J.Point,
		Jm.idiv(self.left + self.right, 2) + (if math.fmod(self.right - self.left, 2) == 1 then Random.Int(2) else 0),
		Jm.idiv(self.top + self.bottom, 2) + (if math.fmod(self.bottom - self.top, 2) == 1 then Random.Int(2) else 0)
	)
end

LevelTransition.TYPE = "type"
LevelTransition.DEST_DEPTH = "dest_depth"
LevelTransition.DEST_BRANCH = "dest_branch"
LevelTransition.DEST_TYPE = "dest_type"

function LevelTransition:storeInBundle(bundle: any)
	bundle:put("left", self.left)
	bundle:put("top", self.top)
	bundle:put("right", self.right)
	bundle:put("bottom", self.bottom)

	bundle:put("center", self.centerCell)

	bundle:put(LevelTransition.TYPE, self.type)
	bundle:put(LevelTransition.DEST_DEPTH, self.destDepth)
	bundle:put(LevelTransition.DEST_BRANCH, self.destBranch)
	bundle:put(LevelTransition.DEST_TYPE, self.destType)
end

function LevelTransition:restoreFromBundle(bundle: any)
	self.left = bundle:getInt("left")
	self.top = bundle:getInt("top")
	self.right = bundle:getInt("right")
	self.bottom = bundle:getInt("bottom")

	self.centerCell = bundle:getInt("center")

	self.type = bundle:getEnum(LevelTransition.TYPE, Type)
	self.destDepth = bundle:getInt(LevelTransition.DEST_DEPTH)
	self.destBranch = bundle:getInt(LevelTransition.DEST_BRANCH)
	if bundle:contains(LevelTransition.DEST_TYPE) then
		self.destType = bundle:getEnum(LevelTransition.DEST_TYPE, Type)
	end
end

return LevelTransition
