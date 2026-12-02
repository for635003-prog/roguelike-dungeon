-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/tweeners/AlphaTweener.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Tweener = J.Tweener
local AlphaTweener = Class.new("com.watabou.noosa.tweeners.AlphaTweener", Tweener)

-- new AlphaTweener(Visual image, float alpha, float time)
function AlphaTweener:init(image: any, alpha: number, time: number)
	Tweener.init(self, image, time)

	self.image = image
	self.start = f32(image:alpha())
	self.delta = f32(alpha - self.start)
end

function AlphaTweener:updateValues(progress: number)
	self.image:alpha(f32(self.start + f32(self.delta * progress)))
end

return AlphaTweener
