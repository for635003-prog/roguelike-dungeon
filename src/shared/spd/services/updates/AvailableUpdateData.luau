-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- services/src/main/java/com/shatteredpixel/shatteredpixeldungeon/services/updates/AvailableUpdateData.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local AvailableUpdateData = Class.new("com.shatteredpixel.shatteredpixeldungeon.services.updates.AvailableUpdateData")

function AvailableUpdateData:init()
	self.versionName = nil
	self.versionCode = 0
	self.desc = nil
	self.URL = nil
end

return AvailableUpdateData
