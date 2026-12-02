-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/MobSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous AlphaTweener and ScaleTweener are instances with onComplete (and updateValues)
-- assigned on them (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local CharSprite = J.CharSprite
local MobSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.MobSprite", CharSprite)

local FADE_TIME = 3
local FALL_TIME = 1

function MobSprite:update()
	local ch = self.ch
	self.sleeping = ch ~= nil and ch:isAlive() and ch.state == ch.SLEEPING
	CharSprite.update(self)
end

function MobSprite:onComplete(anim: any)
	CharSprite.onComplete(self, anim)

	if anim == self._die and self.parent ~= nil then
		local fade = Class.make(J.AlphaTweener, self, 0, FADE_TIME)
		fade.onComplete = function()
			self:killAndErase()
		end
		self.parent:add(fade)
	end
end

function MobSprite:fall()
	self.origin:set(self._width / 2, self._height - CharSprite.tileSize() / 2)
	self.angularSpeed = if J.Random.Int(2) == 0 then -720 else 720
	self.am = 1

	self:hideEmo()

	if self.health ~= nil then
		self.health:killAndErase()
	end

	if self.parent ~= nil then
		local ScaleTweener = J.ScaleTweener
		local tweener = Class.make(ScaleTweener, self, Class.make(J.PointF, 0, 0), FALL_TIME)
		tweener.onComplete = function(t: any)
			self:killAndErase()
			-- `parent` is the tweener's own: an anonymous class finds its inherited field first
			t.parent:erase(t)
		end
		tweener.updateValues = function(t: any, progress: number)
			ScaleTweener.updateValues(t, progress)
			self.y = f32(self.y + f32(12 * J.Game.elapsed))
			self.am = f32(1 - progress)
		end
		self.parent:add(tweener)
	end
end

return MobSprite
