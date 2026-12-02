-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/Scene.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Group = J.Group
local Scene = Class.new("com.watabou.noosa.Scene", Group)

function Scene:create()
	local KeyEvent, KeyBindings, GameAction = J.KeyEvent, J.KeyBindings, J.GameAction
	local scene = self
	self.keyListener = {
		onSignal = function(_listener: any, event: any): boolean
			if J.Game.instance ~= nil and event.pressed then
				if KeyBindings.getActionForKey(event) == GameAction.BACK then
					scene:onBackPressed()
				end
			end
			return false
		end,
	}
	KeyEvent.addKeyListener(self.keyListener)
end

function Scene:destroy()
	if self.keyListener ~= nil then
		J.KeyEvent.removeKeyListener(self.keyListener)
	end
	Group.destroy(self)
end

function Scene:onPause() end

function Scene:onResume() end

function Scene:update()
	Group.update(self)
end

function Scene:camera(): any
	return J.Camera.main
end

function Scene:onBackPressed()
	J.Game.instance:finish()
end

return Scene
