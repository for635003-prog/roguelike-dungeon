-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/MovieClip.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The frame timer is a Java float: it adds Game.elapsed and compares with the delay in float, so a
-- clip changes frame on the same update as the original's (in doubles, four updates of 1/60 s
-- would pass 1/15 s where Java's floats are still equal to it). `listener` is a function (an
-- anonymous MovieClip.Listener) or an object with onComplete (a class implementing it, as
-- CharSprite does). Animation's field `frames` shares its name with the method frames(...), so the
-- field is `_frames` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local MovieClip = Class.new("com.watabou.noosa.MovieClip", Image)

MovieClip.Listener = Class.interface("com.watabou.noosa.MovieClip$Listener")

-- new MovieClip() or new MovieClip(Object tx)
function MovieClip:init(tx: any?)
	Image.init(self, tx)
	self.curAnim = nil
	self.curFrame = 0
	self.frameTimer = 0
	self.finished = false

	self.paused = false

	self.listener = nil
end

function MovieClip:update()
	Image.update(self)
	if not self.paused then
		self:updateAnimation()
	end
end

function MovieClip:looping(): boolean
	return self.curAnim ~= nil and self.curAnim.looped
end

local function onComplete(listener: any, anim: any)
	if type(listener) == "function" then
		listener(anim)
	else
		listener:onComplete(anim)
	end
end

function MovieClip:updateAnimation()
	local curAnim = self.curAnim
	if curAnim ~= nil and curAnim.delay > 0 and (curAnim.looped or not self.finished) then
		local lastFrame = self.curFrame

		self.frameTimer = f32(self.frameTimer + f32(J.Game.elapsed))
		while self.frameTimer > self.curAnim.delay do
			curAnim = self.curAnim
			self.frameTimer = f32(self.frameTimer - curAnim.delay)
			if self.curFrame >= curAnim._frames.length - 1 then
				if curAnim.looped then
					self.curFrame = 0
				else
					self.curFrame = curAnim._frames.length - 1
					self.frameTimer = 0
				end
				self.finished = true
				if self.listener ~= nil then
					onComplete(self.listener, curAnim)
					-- This check can probably be removed
					if self.curAnim == nil then
						return
					end
				end
			else
				self.curFrame += 1
			end
		end

		if self.curFrame ~= lastFrame then
			self:frame(self.curAnim._frames[self.curFrame])
		end
	end
end

-- play(anim) or play(anim, force)
function MovieClip:play(anim: any, force: boolean?)
	if not force and self.curAnim ~= nil and self.curAnim == anim and (self.curAnim.looped or not self.finished) then
		return
	end

	self.curAnim = anim
	self.curFrame = 0
	self.finished = false

	self.frameTimer = 0

	if anim ~= nil then
		self:frame(anim._frames[self.curFrame])
	end
end

-- ---------- MovieClip.Animation ----------

local Animation = Class.new("com.watabou.noosa.MovieClip$Animation")
MovieClip.Animation = Animation

-- new Animation(int fps, boolean looped)
function Animation:init(fps: number, looped: boolean)
	self.delay = f32(1 / fps)
	self._frames = nil
	self.looped = looped
end

-- frames(RectF...) (also with one RectF[]), or frames(TextureFilm film, Object... frames) (also with
-- one Object[])
function Animation:frames(...: any): any
	local JArray = J.JArray
	local first = ...
	if Class.isA(first, J.TextureFilm) then
		local film = first
		local keys = if select("#", ...) == 2 and JArray.isArray((select(2, ...)))
			then select(2, ...)
			else JArray.of(select(2, ...))
		self._frames = JArray.new(keys.length)
		for i = 0, keys.length - 1 do
			self._frames[i] = film:get(keys[i])
		end
		return self
	end
	if select("#", ...) == 1 and (first == nil or JArray.isArray(first)) then
		self._frames = first
	else
		self._frames = JArray.of(...)
	end
	return self
end

function Animation:clone(): any
	return Class.make(Animation, J.Jm.round(f32(1 / self.delay)), self.looped):frames(self._frames)
end

return MovieClip
