-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/tweeners/CameraScrollTweener.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `end` is a Luau keyword, so it is `end_` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Tweener = J.Tweener
local CameraScrollTweener = Class.new("com.watabou.noosa.tweeners.CameraScrollTweener", Tweener)

-- new CameraScrollTweener(Camera camera, PointF pos, float time)
function CameraScrollTweener:init(camera: any, pos: any, time: number)
	Tweener.init(self, camera, time)

	self.camera = camera
	self.start = camera.scroll
	self.end_ = pos
end

function CameraScrollTweener:updateValues(progress: number)
	self.camera.scroll = J.PointF.inter(self.start, self.end_, progress)
end

return CameraScrollTweener
