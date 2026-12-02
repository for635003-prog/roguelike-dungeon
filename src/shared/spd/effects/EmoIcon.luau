-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/EmoIcon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Made by CharSprite. With a camera (a scene is up) the icon is aligned by PixelScene, as in the
-- original. `owner.width` in the subclasses is Visual's field `_width`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local EmoIcon = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.EmoIcon", Image)

function EmoIcon:init(owner: any)
	Image.init(self)

	self.maxSize = 2
	self.timeScale = 1
	self.growing = true

	self.owner = owner
	J.GameScene.add(self)
end

function EmoIcon:update()
	Image.update(self)

	if self.visible then
		local elapsed = J.Game.elapsed
		if self.growing then
			self.scale:set(math.min(f32(self.scale.x + f32(elapsed * self.timeScale)), self.maxSize))
			if self.scale.x >= self.maxSize then
				self.growing = false
			end
		else
			self.scale:set(math.max(f32(self.scale.x - f32(elapsed * self.timeScale)), 1))
			if self.scale.x <= 1 then
				self.growing = true
			end
		end

		if self._camera ~= nil then
			local PixelScene = J.PixelScene
			local center = self:centerPoint()
			local owner = self.owner
			self.x = PixelScene.align(self._camera, owner.x + owner:width() - center.x)
			self.y = PixelScene.align(self._camera, owner.y - center.y)
		end
	end
end

function EmoIcon:centerPoint(): any
	return Class.make(J.PointF, self:width() / 2, self:height() / 2)
end

-- copy(Icons.get(Icons.X))
local function copyIcon(self: any, name: string)
	local Icons = J.Icons
	self:copy(Icons.get(Icons[name]))
end

local function emo(name: string, icon: string, maxSize: number, timeScale: number, upFour: boolean): any
	local cls = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.EmoIcon$" .. name, EmoIcon)
	function cls:init(owner: any)
		EmoIcon.init(self, owner)

		copyIcon(self, icon)

		self.maxSize = f32(maxSize)
		self.timeScale = f32(timeScale)
		self.scale:set(J.Random.Float(1, self.maxSize))

		self.x = f32(owner.x + owner._width - self._width / 2)
		self.y = f32(owner.y - self._height)
	end
	if upFour then
		function cls:centerPoint(): any
			-- centered and significantly up
			return Class.make(J.PointF, self:width() / 2, 4 + self:height() / 2)
		end
	else
		function cls:centerPoint(): any
			-- up and left, and centers at the bottom-left
			return Class.make(J.PointF, f32(2.5) + f32(0.25) * self:width(), f32(2.5) + f32(0.75) * self:height())
		end
	end
	return cls
end

EmoIcon.Sleep = emo("Sleep", "SLEEP", 1.2, 0.5, true)
EmoIcon.Alert = emo("Alert", "ALERT", 1.3, 2, false)
EmoIcon.Investigate = emo("Investigate", "INVESTIGATE", 1.3, 1.5, false)
EmoIcon.Lost = emo("Lost", "LOST", 1.25, 1, false)

return EmoIcon
