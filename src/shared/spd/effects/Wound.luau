-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Wound.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- hit(Char[, angle]) and hit(int pos[, angle]) are one hit(chOrPos, angle?); reset(int) and
-- reset(Visual) are one reset. A cell is only hit with the hero's sprite in a scene, so the
-- tilemap exists then.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Image = J.Image
local Wound = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Wound", Image)

local TIME_TO_FADE = 1

function Wound:init()
	Image.init(self, J.Effects.get(J.Effects.Type.WOUND))
	self:hardlight(1, 0, 0)
	self.origin:set(self._width / 2, self._height / 2)
	self.time = 0
end

function Wound:reset(p: any)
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

function Wound:update()
	Image.update(self)

	self.time = f32(self.time - J.Game.elapsed)
	if self.time <= 0 then
		self:kill()
	else
		local p = f32(self.time / TIME_TO_FADE)
		self:alpha(f32(math.sqrt(p)))
		self.scale.x = 1 + p
	end
end

function Wound.hit(target: any, angle: number?)
	local a = angle or 0
	if type(target) == "number" then
		local parent = J.Dungeon.hero.sprite.parent
		local w = parent:recycle(Wound)
		parent:bringToFront(w)
		w:reset(target)
		w.angle = a
		return
	end
	local ch = target
	if ch.sprite.parent ~= nil then
		local w = ch.sprite.parent:recycle(Wound)
		ch.sprite.parent:bringToFront(w)
		w:reset(ch.sprite)
		w.angle = a
	end
end

return Wound
