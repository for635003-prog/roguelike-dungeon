-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Enchanting.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `color` shares its name with Visual's color(), so it is `_color`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local ItemSprite = J.ItemSprite
local Enchanting = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Enchanting", ItemSprite)

local Phase = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.effects.Enchanting$Phase", {
	"FADE_IN",
	"STATIC",
	"FADE_OUT",
})
Enchanting.Phase = Phase

local FADE_IN_TIME = f32(0.2)
local STATIC_TIME = 1
local FADE_OUT_TIME = f32(0.4)

local ALPHA = f32(0.6)

function Enchanting:init(item: any)
	ItemSprite.init(self, item:image(), nil)
	--originToCenter();

	self.target = nil

	if item:glowing() ~= nil then
		self._color = item:glowing().color
	else
		self._color = -1
	end

	self.phase = Phase.FADE_IN
	self.duration = FADE_IN_TIME
	self.passed = 0
end

function Enchanting:update()
	ItemSprite.update(self)

	local sprite = self.target.sprite
	self.x = sprite:center().x - self:width() / 2
	self.y = sprite.y - 8 - self:height() / 2

	local phase = self.phase
	if phase == Phase.FADE_IN then
		self:alpha(f32(self.passed / self.duration) * ALPHA)
		self.scale:set(f32(self.passed / self.duration))
	elseif phase == Phase.STATIC then
		if self._color ~= -1 then
			self:tint(self._color, f32(self.passed / self.duration) * f32(0.8))
		end
	elseif phase == Phase.FADE_OUT then
		self:alpha((1 - f32(self.passed / self.duration)) * ALPHA)
		self.scale:set(1 + f32(self.passed / self.duration))
	end

	self.passed = f32(self.passed + J.Game.elapsed)
	if self.passed > self.duration then
		if phase == Phase.FADE_IN then
			self.phase = Phase.STATIC
			self.duration = STATIC_TIME
		elseif phase == Phase.STATIC then
			self.phase = Phase.FADE_OUT
			self.duration = FADE_OUT_TIME
		elseif phase == Phase.FADE_OUT then
			self:kill()
		end
		self.passed = 0
	end
end

function Enchanting.show(ch: any, item: any)
	if not ch.sprite.visible then
		return
	end

	local sprite = Class.make(Enchanting, item)
	sprite.target = ch
	ch.sprite.parent:add(sprite)
end

return Enchanting
