-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/CellEmitter.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene and DungeonTilemap belong to the scenes and tiles packages.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local CellEmitter = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.CellEmitter")

local function sceneEmitter(floor: boolean): any
	local GameScene = J.GameScene
	return if floor then GameScene.floorEmitter() else GameScene.emitter()
end

function CellEmitter.floor(cell: number): any
	local emitter = sceneEmitter(true)
	local DungeonTilemap = J.DungeonTilemap
	local p = DungeonTilemap.tileToWorld(cell)
	emitter:pos(p.x, p.y, DungeonTilemap.SIZE, DungeonTilemap.SIZE)
	return emitter
end

function CellEmitter.get(cell: number): any
	local emitter = sceneEmitter(false)
	local DungeonTilemap = J.DungeonTilemap
	local p = DungeonTilemap.tileToWorld(cell)
	emitter:pos(p.x, p.y, DungeonTilemap.SIZE, DungeonTilemap.SIZE)
	return emitter
end

function CellEmitter.center(cell: number): any
	local emitter = sceneEmitter(false)
	local DungeonTilemap = J.DungeonTilemap
	local p = DungeonTilemap.tileToWorld(cell)
	emitter:pos(p.x + DungeonTilemap.SIZE // 2, p.y + DungeonTilemap.SIZE // 2)
	return emitter
end

function CellEmitter.bottom(cell: number): any
	local emitter = sceneEmitter(false)
	local DungeonTilemap = J.DungeonTilemap
	local p = DungeonTilemap.tileToWorld(cell)
	emitter:pos(p.x, p.y + DungeonTilemap.SIZE, DungeonTilemap.SIZE, 0)
	return emitter
end

return CellEmitter
