-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/tweeners/PosTweener.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `end` is a Luau keyword, so it is `end_` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Tweener = J.Tweener
local PosTweener = Class.new("com.watabou.noosa.tweeners.PosTweener", Tweener)

-- new PosTweener(Visual visual, PointF pos, float time)
function PosTweener:init(visual: any, pos: any, time: number)
	Tweener.init(self, visual, time)

	self.visual = visual
	self.start = visual:point()
	self.end_ = pos
end

function PosTweener:updateValues(progress: number)
	self.visual:point(J.PointF.inter(self.start, self.end_, progress))
end

return PosTweener
