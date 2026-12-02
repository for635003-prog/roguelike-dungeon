-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/input/GameAction.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `code` and `name` share their names with the getters code() and name(), so the
-- fields are `_code` and `_name` (docs/PORTING.md section 3). An action's code is its place in the
-- order the actions were made: GameAction's five, then SPDAction's when that class loads.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

-- This is similar to an enum, but we don't use that because subclasses should be able to add actions
local GameAction = Class.new("com.watabou.input.GameAction")

-- new GameAction(name), protected
function GameAction:init(name: string)
	self._code = GameAction.ALL_ACTIONS:size()
	self._name = name

	GameAction.ALL_ACTIONS:add(self)
end

function GameAction:code(): number
	return self._code
end

function GameAction:name(): string
	return self._name
end

function GameAction:equals(o: any): boolean
	return Class.isA(o, GameAction) and o._code == self._code
end

function GameAction.__clinit()
	-- private static
	GameAction.ALL_ACTIONS = Class.make(J.ArrayList)

	GameAction.NONE = Class.make(GameAction, "none")
	GameAction.BACK = Class.make(GameAction, "back")

	GameAction.LEFT_CLICK = Class.make(GameAction, "left_click")
	GameAction.RIGHT_CLICK = Class.make(GameAction, "right_click")
	GameAction.MIDDLE_CLICK = Class.make(GameAction, "middle_click")
end

function GameAction.allActions(): any
	return Class.make(J.ArrayList, GameAction.ALL_ACTIONS)
end

function GameAction.totalActions(): number
	return GameAction.ALL_ACTIONS:size()
end

return GameAction
