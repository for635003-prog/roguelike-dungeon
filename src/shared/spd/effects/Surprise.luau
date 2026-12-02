-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Surprise.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- hit(Char[, angle]) and hit(int pos[, angle]) are one hit(chOrPos, angle?); reset(int) and
-- reset(Visual) are one reset. A cell is only hit with the hero's sprite in a scene, so the
-- tilemap exists then.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Surprise = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Surprise", Image)

local TIME_TO_FADE = 1

function Surprise:init()
	Image.init(self, J.Effects.get(J.Effects.Type.EXCLAMATION))
	self.origin:set(self._width / 2, self._height / 2)
	self.time = 0
end

function Surprise:reset(p: any)
	self:revive()

	if type(p) == "number" then
		local width = J.Dungeon.level:width()
		local SIZE = J.DungeonTilemap.SIZE
		self.x = f32((p % width) * SIZE + f32(SIZE - self._width) / 2)
		self.y = f32((p // width) * SIZE + f32(SIZE - self._height) / 2)
	else
		self:point(p:center(self))
	end

	self.time = TIME_TO_FADE
end

function Surprise:update()
	Image.update(self)

	self.time = f32(self.time - J.Game.elapsed)
	if self.time <= 0 then
		self:kill()
	else
		local p = f32(self.time / TIME_TO_FADE)
		self:alpha(f32(math.sqrt(p)))
		self.scale.y = 1 + p
		self.scale.x = 1 + p / 4
	end
end

function Surprise.hit(target: any, angle: number?)
	local a = angle or 0
	if type(target) == "number" then
		local parent = J.Dungeon.hero.sprite.parent
		local s = parent:recycle(Surprise)
		parent:bringToFront(s)
		s:reset(target)
		s.angle = a
		return
	end
	local ch = target
	if ch.sprite ~= nil and ch.sprite.parent ~= nil then
		local s = ch.sprite.parent:recycle(Surprise)
		ch.sprite.parent:bringToFront(s)
		s:reset(ch.sprite)
		s.angle = a
	end
end

return Surprise
