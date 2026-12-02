-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndError.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local WndTitledMessage = J.WndTitledMessage
local WndError = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndError", WndTitledMessage)

function WndError:init(message: string)
	local Icons = J.Icons
	WndTitledMessage.init(self, Icons.get(Icons.WARNING), J.Messages.get(WndError, "title"), message)
end

return WndError
