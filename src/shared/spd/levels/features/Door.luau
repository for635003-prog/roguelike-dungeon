-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/features/Door.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Door = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.features.Door")

local GameScene = J.GameScene

function Door.enter(pos: number)
	local Dungeon = J.Dungeon
	J.Level.set(pos, J.Terrain.OPEN_DOOR)
	GameScene.updateMap(pos)

	if Dungeon.level.heroFOV[pos] then
		Dungeon.observe()
		J.Sample.INSTANCE:play(J.Assets.Sounds.OPEN)
	end
end

function Door.leave(pos: number)
	local Dungeon = J.Dungeon
	local chars = 0

	for _, ch in J.Actor.chars() do
		if ch.pos == pos then
			chars += 1
		end
	end

	--door does not shut if anything else is also on it
	if Dungeon.level.heaps:get(pos) == nil and chars <= 1 then
		J.Level.set(pos, J.Terrain.DOOR)
		GameScene.updateMap(pos)
		if Dungeon.level.heroFOV[pos] then
			Dungeon.observe()
		end
	end
end

return Door
