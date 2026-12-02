-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Banner.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructors Banner(Image sample) and Banner(Object tx) are one init, told apart by the
-- argument (an Image is copied). show(color, fadeTime) and show(color, fadeTime, showTime) are one
-- method. The private enum State is a JEnum of the class. The field `color` is `_color`: Visual has
-- a method color() (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Banner = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Banner", Image)

local State = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.ui.Banner$State", {
	"FADE_IN",
	"STATIC",
	"FADE_OUT",
})
Banner.State = State

function Banner:init(source: any)
	self.state = nil
	self.time = 0
	self._color = 0
	self.fadeTime = 0
	self.showTime = 0
	if Class.isA(source, Image) then
		Image.init(self)
		self:copy(source)
	else
		Image.init(self, source)
	end
	self:alpha(0)
end

-- show(color, fadeTime) shows until killed (showTime Float.MAX_VALUE)
function Banner:show(color: number, fadeTime: number, showTime: number?)
	self._color = color
	self.fadeTime = f32(fadeTime)
	self.showTime = f32(showTime or J.Jm.FLOAT_MAX)

	self.state = State.FADE_IN

	self.time = self.fadeTime
end

function Banner:update()
	Image.update(self)

	self.time = f32(self.time - J.Game.elapsed)
	if self.time >= 0 then
		local p = f32(self.time / self.fadeTime)

		local state = self.state
		if state == State.FADE_IN then
			self:tint(self._color, p)
			self:alpha(1 - p)
		elseif state == State.STATIC then
			self:resetColor()
		elseif state == State.FADE_OUT then
			self:resetColor()
			self:alpha(p)
		end
	else
		local state = self.state
		if state == State.FADE_IN then
			self.time = self.showTime
			self.state = State.STATIC
		elseif state == State.STATIC then
			self.time = self.fadeTime
			self.state = State.FADE_OUT
		elseif state == State.FADE_OUT then
			self:killAndErase()
		end
	end
end

return Banner
