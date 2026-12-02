-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/remains/BowFragment.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RemainsItem = J.RemainsItem
local BowFragment = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.remains.BowFragment", RemainsItem)

function BowFragment:init()
	RemainsItem.init(self)
	self._image = J.ItemSpriteSheet.BOW_FRAGMENT
end

function BowFragment:doEffect(hero: any)
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Level = J.Level
	local GameScene = J.GameScene
	local grassCells = Class.make(J.ArrayList)
	for _, i in J.PathFinder.NEIGHBOURS9 do
		grassCells:add(hero.pos + i)
	end
	J.Random.shuffleList(grassCells)
	for _, grassCell in grassCells do
		local m = Dungeon.level.map[grassCell]
		if m == Terrain.EMPTY or m == Terrain.EMBERS or m == Terrain.EMPTY_DECO then
			Level.set(grassCell, Terrain.GRASS)
			GameScene.updateMap(grassCell)
		end
		J.CellEmitter.get(grassCell):burst(J.LeafParticle.LEVEL_SPECIFIC, 4)
	end
	-- 5 cells total
	local totalGrassCells = 5
	while grassCells:size() > totalGrassCells do
		grassCells:removeAt(0)
	end
	for _, grassCell in grassCells do
		local t = Dungeon.level.map[grassCell]
		if
			(
				t == Terrain.EMPTY
				or t == Terrain.EMPTY_DECO
				or t == Terrain.EMBERS
				or t == Terrain.GRASS
				or t == Terrain.FURROWED_GRASS
			) and Dungeon.level.plants:get(grassCell) == nil
		then
			Level.set(grassCell, Terrain.HIGH_GRASS)
			GameScene.updateMap(grassCell)
		end
	end
	Dungeon.observe()
	J.Sample.INSTANCE:play(J.Assets.Sounds.PLANT)
end

return BowFragment
