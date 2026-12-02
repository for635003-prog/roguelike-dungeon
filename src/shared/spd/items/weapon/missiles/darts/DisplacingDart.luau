-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/DisplacingDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local DisplacingDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.DisplacingDart", TippedDart)

function DisplacingDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.DISPLACING_DART or 0
end

function DisplacingDart:proc(attacker: any, defender: any, damage: number): number
	--only display enemies when processing charge shot
	if self.processingChargedShot and attacker.alignment == defender.alignment then
		return TippedDart.proc(self, attacker, defender, damage)
	end

	local Dungeon = J.Dungeon
	local Char = J.Char
	local Actor = J.Actor
	--attempts to teleport the enemy to a position 8-10 cells away from the hero
	--prioritizes the closest visible cell to the defender, or closest non-visible if no visible are present
	--grants vision on the defender if teleport goes to non-visible
	if not defender:properties():contains(Char.Property.IMMOVABLE) then
		local visiblePositions = Class.make(J.ArrayList)
		local nonVisiblePositions = Class.make(J.ArrayList)

		local PathFinder = J.PathFinder
		local level = Dungeon.level
		PathFinder.buildDistanceMap(attacker.pos, J.BArray.or_(level.passable, level.avoid, nil))
		for pos = 0, level:length() - 1 do
			if
				level.passable[pos]
				and PathFinder.distance[pos] >= 8
				and PathFinder.distance[pos] <= 10
				and (not Char.hasProp(defender, Char.Property.LARGE) or level.openSpace[pos])
				and Actor.findChar(pos) == nil
			then
				if level.heroFOV[pos] then
					visiblePositions:add(pos)
				else
					nonVisiblePositions:add(pos)
				end
			end
		end
		local chosenPos = -1
		if not visiblePositions:isEmpty() then
			for _, pos in visiblePositions do
				if
					chosenPos == -1
					or level:trueDistance(defender.pos, chosenPos) > level:trueDistance(defender.pos, pos)
				then
					chosenPos = pos
				end
			end
		else
			for _, pos in nonVisiblePositions do
				if
					chosenPos == -1
					or level:trueDistance(defender.pos, chosenPos) > level:trueDistance(defender.pos, pos)
				then
					chosenPos = pos
				end
			end
		end

		if chosenPos ~= -1 then
			J.ScrollOfTeleportation.appear(defender, chosenPos)
			Dungeon.level:occupyCell(defender)
			if defender == Dungeon.hero then
				Dungeon.observe()
				J.GameScene.updateFog()
			elseif not Dungeon.level.heroFOV[chosenPos] then
				local CharAwareness = J.TalismanOfForesight.CharAwareness
				J.Buff.append(attacker, CharAwareness, 5).charID = defender:id()
			end
		end
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return DisplacingDart
