-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/mechanics/ConeAOE.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The arc is scanned in float32, as Java does (including the loop variable), so the same cells
-- are found. cells is a HashSet<Integer> and iterates in Java's order.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32, toInt = Jm.f32, Jm.toInt
local floor = math.floor

--a cone made of up several ballisticas scanning in an arc
local ConeAOE = Class.new("com.shatteredpixel.shatteredpixeldungeon.mechanics.ConeAOE")

-- ConeAOE(Ballistica core, float degrees) and
-- ConeAOE(Ballistica core, float maxDist, float degrees, int ballisticaParams)
function ConeAOE:init(core: any, maxDist: number, degrees: number?, ballisticaParams: number?)
	if degrees == nil then
		self:init(core, math.huge, maxDist, core.collisionProperties)
		return
	end

	self.outerRays = Class.make(J.ArrayList)
	self.rays = Class.make(J.ArrayList)
	self.cells = Class.make(J.HashSet)

	local level = J.Dungeon.level
	local PointF = J.PointF
	local GameMath = J.GameMath
	local G2R = PointF.G2R

	self.coreRay = core

	--we want to use true coordinates for our trig functions, not game cells
	-- so get the center of from and to as points
	local fromP = Class.make(PointF, level:cellToPoint(core.sourcePos))
	fromP.x = f32(fromP.x + 0.5)
	fromP.y = f32(fromP.y + 0.5)

	local toP = Class.make(PointF, level:cellToPoint(core.collisionPos))
	toP.x = f32(toP.x + 0.5)
	toP.y = f32(toP.y + 0.5)

	--clamp distance of cone to maxDist (in true distance, not game distance)
	if PointF.distance(fromP, toP) > maxDist then
		toP = PointF.inter(fromP, toP, f32(maxDist / PointF.distance(fromP, toP)))
	end

	--now we can get the circle's radius. We bump it by 0.5 as we want the cone to reach
	-- The edge of the target cell, not the center.
	local circleRadius = PointF.distance(fromP, toP)
	circleRadius = f32(circleRadius + 0.5)

	--Now we find every unique cell along the outer arc of our cone.
	local scan = Class.make(PointF)
	local scanInt = Class.make(J.Point)
	local initalAngle = f32(PointF.angle(fromP, toP) / G2R)
	--want to preserve order so that our collection of rays is going clockwise
	local targetCells = Class.make(J.LinkedHashSet)
	local outerCells = Class.make(J.LinkedHashSet)

	--cast a ray every 0.5 degrees in a clockwise arc, to find cells along the cone's outer arc
	local a = f32(initalAngle + f32(degrees / 2))
	while a >= f32(initalAngle - f32(degrees / 2)) do
		scan:polar(f32(a * G2R), circleRadius)
		scan:offset(fromP)
		scan.x = f32(scan.x + (if fromP.x > scan.x then 0.5 else -0.5))
		scan.y = f32(scan.y + (if fromP.y > scan.y then 0.5 else -0.5))
		scanInt:set(
			toInt(GameMath.gate(0, toInt(floor(scan.x)), level:width() - 1)),
			toInt(GameMath.gate(0, toInt(floor(scan.y)), level:height() - 1))
		)
		targetCells:add(level:pointToCell(scanInt))
		outerCells:add(level:pointToCell(scanInt))
		--if the cone is large enough, also cast rays to cells just inside of the outer arc
		-- this helps fill in any holes when casting rays
		if circleRadius >= 4 then
			scan:polar(f32(a * G2R), f32(circleRadius - 1))
			scan:offset(fromP)
			scan.x = f32(scan.x + (if fromP.x > scan.x then 0.5 else -0.5))
			scan.y = f32(scan.y + (if fromP.y > scan.y then 0.5 else -0.5))
			scanInt:set(
				toInt(GameMath.gate(0, toInt(floor(scan.x)), level:width() - 1)),
				toInt(GameMath.gate(0, toInt(floor(scan.y)), level:height() - 1))
			)
			targetCells:add(level:pointToCell(scanInt))
		end
		a = f32(a - 0.5)
	end

	--cast a ray to each found cell, these make up the cone
	--we don't add the core ray as its collision properties may differ from the cone
	local Ballistica = J.Ballistica
	for _, c in targetCells do
		local ray = Class.make(Ballistica, core.sourcePos, c, ballisticaParams)
		self.cells:addAll(ray:subPath(1, ray.dist))
		self.rays:add(ray)
		if outerCells:contains(c) then
			self.outerRays:add(ray)
		end
	end
end

return ConeAOE
