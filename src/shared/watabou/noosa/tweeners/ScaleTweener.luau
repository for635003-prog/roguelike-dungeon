-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/tweeners/ScaleTweener.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `end` is a Luau keyword, so it is `end_` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Tweener = J.Tweener
local ScaleTweener = Class.new("com.watabou.noosa.tweeners.ScaleTweener", Tweener)

-- new ScaleTweener(Visual visual, PointF scale, float time)
function ScaleTweener:init(visual: any, scale: any, time: number)
	Tweener.init(self, visual, time)

	self.visual = visual
	self.start = visual.scale
	self.end_ = scale
end

function ScaleTweener:updateValues(progress: number)
	self.visual.scale = J.PointF.inter(self.start, self.end_, progress)
end

return ScaleTweener
