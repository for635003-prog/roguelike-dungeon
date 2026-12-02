-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/tweeners/Delayer.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Tweener = J.Tweener
local Delayer = Class.new("com.watabou.noosa.tweeners.Delayer", Tweener)

-- new Delayer() or new Delayer(float time)
function Delayer:init(time: number?)
	Tweener.init(self, nil, time or 0)
end

function Delayer:updateValues(_progress: number) end

return Delayer
