-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/DiscardedItemSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local ItemSprite = J.ItemSprite
local DiscardedItemSprite =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.DiscardedItemSprite", ItemSprite)

-- drop(); drop(int from) is ItemSprite's, which calls this one
function DiscardedItemSprite:drop(from: number?)
	if from ~= nil then
		ItemSprite.drop(self, from)
		return
	end
	self.scale:set(1)
	self.am = 1
	if self.emitter ~= nil then
		self.emitter:killAndErase()
	end

	self.origin:set(self._width / 2, self._height - J.CharSprite.tileSize() / 2)
	self.angularSpeed = 720
end

function DiscardedItemSprite:update()
	ItemSprite.update(self)

	local elapsed = J.Game.elapsed
	self.scale.x = f32(self.scale.x - elapsed)
	self.scale:set(self.scale.x)
	self.y = f32(self.y + f32(12 * elapsed))
	self.am = f32(self.am - elapsed)
	if self.am <= 0 then
		self:remove()
	end
end

return DiscardedItemSprite
