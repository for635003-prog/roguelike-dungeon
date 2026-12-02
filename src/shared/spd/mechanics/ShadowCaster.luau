--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/mechanics/ShadowCaster.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Field of view by recursive shadowcasting, run for the hero and every awake mob each turn.
-- fieldOfView and blocking are 0-based boolean JArrays. Java throws when a scan leaves the arrays
-- (a view near a map edge with no wall) and the catch clears the whole view; a JArray read out of
-- range is only nil, so the scan checks the index where Java would throw.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local JArray = J.JArray

local toInt = Jm.toInt
local floor, ceil, min = math.floor, math.ceil, math.min

--based on: http://www.roguebasin.com/index.php?title=FOV_using_recursive_shadowcasting
local ShadowCaster = Class.new("com.shatteredpixel.shatteredpixeldungeon.mechanics.ShadowCaster")

local MAX_DISTANCE = 20
ShadowCaster.MAX_DISTANCE = MAX_DISTANCE

--max length of rows as FOV moves out, for each FOV distance
--This is used to make the overall FOV circular, instead of square
local rounding = JArray.new(MAX_DISTANCE + 1)
for i = 1, MAX_DISTANCE do
	rounding[i] = JArray.new(i + 1, 0)
	for j = 1, i do
		--testing the middle of a cell, so we use i + 0.5
		rounding[i][j] = toInt(min(j, Jm.round(i * math.cos(math.asin(j / (i + 0.5))))))
	end
end
ShadowCaster.rounding = rounding

local function outOfBounds(index: number, length: number)
	error(string.format("ArrayIndexOutOfBoundsException: Index %d out of bounds for length %d", index, length), 0)
end

--scans a single 45 degree octant of the FOV.
--This can add up to a whole FOV by mirroring in X(mX), Y(mY), and X=Y(mXY)
local function scanOctant(
	distance: number,
	fov: any,
	blocking: any,
	row: number,
	x: number,
	y: number,
	w: number,
	lSlope: number,
	rSlope: number,
	mX: number,
	mY: number,
	mXY: boolean
)
	local inBlocking = false
	local start, finish

	if distance < 0 then
		outOfBounds(distance, rounding.length)
	end
	local roundingAtDist
	if distance == 2 then
		--at a visibility distance of 2 we fill in the corners of vision
		-- as otherwise this vision range disproportionately punishes diagonal movement,
		-- even though removing corners is technically correct
		roundingAtDist = JArray.clone(rounding[distance])
		roundingAtDist[2] = 2
	else
		roundingAtDist = rounding[distance]
	end

	-- where an index stops being inside both arrays
	local limit = min(fov.length, blocking.length)

	--calculations are offset by 0.5 because FOV is coming from the center of the source cell

	--for each row, starting with the current one
	while row <= distance do
		--if we have negative space to traverse, just quit.
		if rSlope < lSlope then
			return
		end

		--we offset by slightly less than 0.5 to account for slopes just touching a cell
		if lSlope == 0 then
			start = 0
		else
			start = toInt(floor((row - 0.5) * lSlope + 0.499))
		end

		if rSlope == 1 then
			finish = roundingAtDist[row]
		else
			finish = min(roundingAtDist[row], toInt(ceil((row + 0.5) * rSlope - 0.499)))
		end

		--coordinates of source
		local cell = x + y * w

		--plus coordinates of current cell (including mirroring in x, y, and x=y)
		if mXY then
			cell += mX * start * w + mY * row
		else
			cell += mX * start + mY * row * w
		end

		--for each column in this row, which
		for col = start, finish do
			--handles the error case of the slope value at the end of a cell being 1 farther
			-- along then at the beginning of the cell, and that earlier cell is vision blocking
			if col == finish and inBlocking and toInt(ceil((row - 0.5) * rSlope - 0.499)) ~= finish then
				break
			end

			if cell < 0 or cell >= limit then
				outOfBounds(cell, limit)
			end

			fov[cell] = true

			if blocking[cell] then
				if not inBlocking then
					inBlocking = true

					--start a new scan, 1 row deeper, ending at the left side of current cell
					if col ~= start then
						scanOctant(
							distance,
							fov,
							blocking,
							row + 1,
							x,
							y,
							w,
							lSlope,
							--change in x over change in y
							(col - 0.5) / (row + 0.5),
							mX,
							mY,
							mXY
						)
					end
				end
			else
				if inBlocking then
					inBlocking = false

					--restrict current scan to the left side of current cell for future rows

					--change in x over change in y
					lSlope = (col - 0.5) / (row - 0.5)
				end
			end

			if not mXY then
				cell += mX
			else
				cell += mX * w
			end
		end

		--if the row ends in a blocking cell, this scan is finished.
		if inBlocking then
			return
		end
		row += 1
	end
end

--scans octants, clockwise
local function scanAll(distance: number, fieldOfView: any, blocking: any, x: number, y: number, w: number)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, 1, -1, false)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, -1, 1, true)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, 1, 1, true)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, 1, 1, false)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, -1, 1, false)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, 1, -1, true)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, -1, -1, true)
	scanOctant(distance, fieldOfView, blocking, 1, x, y, w, 0.0, 1.0, -1, -1, false)
end

function ShadowCaster.castShadow(x: number, y: number, w: number, fieldOfView: any, blocking: any, distance: number)
	if distance >= MAX_DISTANCE then
		distance = MAX_DISTANCE
	end

	J.BArray.setFalse(fieldOfView)

	--set source cell to true
	fieldOfView[y * w + x] = true

	local ok, e = pcall(scanAll, distance, fieldOfView, blocking, x, y, w)
	if not ok then
		J.ShatteredPixelDungeon.reportException(e)
		J.BArray.setFalse(fieldOfView)
	end
end

return ShadowCaster
