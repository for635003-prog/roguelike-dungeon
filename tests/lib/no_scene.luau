-- A game with no scene up, as the oracles run one: GameScene's statics see no scene, and its
-- private static cell selector is an object made without its constructor (the oracles'
-- Unsafe.allocateInstance(CellSelector.class)), so Hero.interrupt, Item.execute and
-- GameScene.cancel can reset its held keys where the original would otherwise throw.
local M = {}

-- sets the bare cell selector; returns a function that puts the previous one back
function M.cellSelector(J: any): () -> ()
	local GameScene = J.GameScene
	local old = GameScene.cellSelector()
	GameScene.setCellSelector(setmetatable({}, J.CellSelector))
	return function()
		GameScene.setCellSelector(old)
	end
end

-- whether an error is the one the original throws where it reaches for a scene that is not there
-- (a NullPointerException: GameScene.emitter() is null with no scene, so CellEmitter throws)
function M.isNpe(err: any): boolean
	return string.find(tostring(err), "attempt to index nil", 1, true) ~= nil
end

-- The CellEmitter stub some oracles compile ahead of the original's (tools/oracle/stubs-traps,
-- stubs-wands): every call hands out an emitter that belongs to nothing and starts nothing. Returns
-- a function that puts the port's class back.
function M.quietCellEmitter(J: any): () -> ()
	local function quiet(_cell: number): any
		local e = J.Class.make(J.Emitter)
		e.start = function() end
		return e
	end
	local before = rawget(J, "CellEmitter")
	rawset(J, "CellEmitter", { floor = quiet, get = quiet, center = quiet, bottom = quiet })
	return function()
		rawset(J, "CellEmitter", before)
	end
end

-- GameScene.scene as some oracles set it: a GameScene made without create() (Unsafe), every field of
-- type Group holding a new Group, so effects have somewhere to go. Returns a function that takes
-- the scene down again.
local GROUPS = {
	"terrain",
	"customTiles",
	"levelVisuals",
	"customTerrain",
	"levelWallVisuals",
	"customWalls",
	"ripples",
	"plants",
	"traps",
	"heaps",
	"mobs",
	"floorEmitters",
	"emitters",
	"effects",
	"gases",
	"spells",
	"statuses",
	"emoicons",
	"overFogEffects",
	"checkedCells",
	"targetedCells",
	"healthIndicators",
}
function M.bareScene(J: any): () -> ()
	local scene = setmetatable({}, J.GameScene)
	for _, name in GROUPS do
		scene[name] = J.Class.make(J.Group)
	end
	local before = J.GameScene.scene
	J.GameScene.scene = scene
	return function()
		J.GameScene.scene = before
	end
end

return M
