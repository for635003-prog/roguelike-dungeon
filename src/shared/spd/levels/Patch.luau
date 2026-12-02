--!native
-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/Patch.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `fill` is a float in the original, so its arithmetic is rounded to float32 (docs/PORTING.md
-- section 5). Checked against the compiled original by tests/spec/level_core.spec.luau
-- (tools/oracle/LevelCoreOracle.java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32

local Patch = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.Patch")

--[[
	fill is the initial seeded fill rate when creating a random boolean array.

	clustering is the number of clustering passes done on then array, to create patches.
	each clustering pass is basically a 3x3 mask filter but with rounding to true or false
	high clustering values will produce more concentrated patches,
	but any amount of clustering will rapidly push fill rates towards 1.0f or 0.0f
	The closer the fill rate is to 0.5f the weaker this pushing will be.

	forceFillRate adjusts the algorithm to force fill rate to be consistent despite clustering.
	this is achieved by firstly pulling the initial fill value towards 0.5f
	and then by manually filling in or emptying cells after clustering, until the fill rate is
	achieved. This is tracked with the fillDiff variable.
]]
function Patch.generate(w: number, h: number, fill: number, clustering: number, forceFillRate: boolean): any
	local Random = J.Random
	-- a float parameter
	fill = f32(fill)

	local length = w * h

	local cur = JArray.new(length, false)
	local off = JArray.new(length, false)

	-- int * float is a float, and Math.round(float) gives an int
	local fillDiff = -Jm.round(f32(length * fill))

	if forceFillRate and clustering > 0 then
		fill = f32(fill + f32(f32(0.5 - fill) * 0.5))
	end

	for i = 0, length - 1 do
		off[i] = Random.Float() < fill
		if off[i] then
			fillDiff += 1
		end
	end

	for _ = 0, clustering - 1 do
		for y = 0, h - 1 do
			for x = 0, w - 1 do
				local pos = x + y * w
				local count = 0
				local neighbours = 0

				if y > 0 then
					if x > 0 then
						if off[pos - w - 1] then
							count += 1
						end
						neighbours += 1
					end
					if off[pos - w] then
						count += 1
					end
					neighbours += 1
					if x < (w - 1) then
						if off[pos - w + 1] then
							count += 1
						end
						neighbours += 1
					end
				end

				if x > 0 then
					if off[pos - 1] then
						count += 1
					end
					neighbours += 1
				end
				if off[pos] then
					count += 1
				end
				neighbours += 1
				if x < (w - 1) then
					if off[pos + 1] then
						count += 1
					end
					neighbours += 1
				end

				if y < (h - 1) then
					if x > 0 then
						if off[pos + w - 1] then
							count += 1
						end
						neighbours += 1
					end
					if off[pos + w] then
						count += 1
					end
					neighbours += 1
					if x < (w - 1) then
						if off[pos + w + 1] then
							count += 1
						end
						neighbours += 1
					end
				end

				cur[pos] = 2 * count >= neighbours
				if cur[pos] ~= off[pos] then
					fillDiff += if cur[pos] then 1 else -1
				end
			end
		end

		local tmp = cur
		cur = off
		off = tmp
	end

	--even if force fill rate is on, only do this if we have some kind of border
	if forceFillRate and math.min(w, h) > 2 then
		local neighbours = JArray.of(-w - 1, -w, -w + 1, -1, 0, 1, w - 1, w, w + 1)
		local growing = fillDiff < 0

		while fillDiff ~= 0 do
			local cell
			local tries = 0

			--random cell, not in the map's borders
			-- try length/10 times to find a cell we can grow from, and not start a new patch/hole
			repeat
				cell = Random.Int(1, w - 1) + Random.Int(1, h - 1) * w
				tries += 1
			until not (off[cell] ~= growing and tries * 10 < length)

			for _, i in neighbours do
				if fillDiff ~= 0 and off[cell + i] ~= growing then
					off[cell + i] = growing
					fillDiff += if growing then 1 else -1
				end
			end
		end
	end

	return off
end

return Patch
