-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/tweeners/Tweener.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Times are Java floats (f32), so a tweener snaps and ends on the same update as the original's.
-- `listener` is a function (an anonymous Tweener.Listener) or an object with onComplete. An
-- anonymous subclass that overrides onComplete or updateValues sets them on the instance
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Gizmo = J.Gizmo
local Tweener = Class.new("com.watabou.noosa.tweeners.Tweener", Gizmo)

Tweener.Listener = Class.interface("com.watabou.noosa.tweeners.Tweener$Listener")

-- new Tweener(Gizmo target, float interval)
function Tweener:init(target: any, interval: number)
	Gizmo.init(self)

	self.target = target
	self.interval = f32(interval)

	self.elapsed = 0

	self.listener = nil
end

function Tweener:update()
	if self.elapsed < 0 then
		self:onComplete()
		self:kill()
		return
	end
	local elapsed = f32(J.Game.elapsed)
	self.elapsed = f32(self.elapsed + elapsed)

	-- it's better to skip this frame ahead and finish one frame early
	-- if doing one more frame would result in lots of overshoot
	if f32(self.interval - self.elapsed) < f32(elapsed / 2) then
		self.elapsed = self.interval
	end

	if self.elapsed >= self.interval then
		self:updateValues(1)
		self:onComplete()
		self:kill()
	else
		self:updateValues(f32(self.elapsed / self.interval))
	end
end

function Tweener:stop(complete: boolean)
	self.elapsed = if complete then self.interval else -1
end

function Tweener:onComplete()
	local listener = self.listener
	if listener ~= nil then
		if type(listener) == "function" then
			listener(self)
		else
			listener:onComplete(self)
		end
	end
end

-- abstract
function Tweener:updateValues(_progress: number)
	error("Tweener.updateValues is abstract", 2)
end

return Tweener
