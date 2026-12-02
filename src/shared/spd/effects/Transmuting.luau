-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Transmuting.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new Transmuting(Item, Item) and new Transmuting(Talent, Talent) are one init, told apart by
-- the first argument; so are the two show()s. The images are ItemSprite for items and TalentIcon
-- for talents.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local Transmuting = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Transmuting", Component)

local Phase = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.effects.Transmuting$Phase", {
	"FADE_IN",
	"TRANSMUTING",
	"FADE_OUT",
})
Transmuting.Phase = Phase

local FADE_IN_TIME = f32(0.2)
local TRANSMUTING_TIME = f32(1.4)
local FADE_OUT_TIME = f32(0.4)

local ALPHA = f32(0.6)

-- the class of the images for this pair: ItemSprite for items, TalentIcon for talents
local function imageClassName(old: any): string
	return if Class.isA(old, J.Item) then "ItemSprite" else "TalentIcon"
end

function Transmuting:init(old: any, new: any)
	Component.init(self)

	self.target = nil

	local cls = J[imageClassName(old)]

	self.oldSprite = Class.make(cls, old)
	self.oldSprite:originToCenter()
	self:add(self.oldSprite)
	self.newSprite = Class.make(cls, new)
	self.newSprite:originToCenter()
	self:add(self.newSprite)

	self.oldSprite:alpha(0)
	self.newSprite:alpha(0)

	self.phase = Phase.FADE_IN
	self.duration = FADE_IN_TIME
	self.passed = 0
end

function Transmuting:update()
	Component.update(self)

	local oldSprite, newSprite = self.oldSprite, self.newSprite

	if self.passed == 0 then
		local sprite = self.target.sprite
		oldSprite.x = sprite:center().x - oldSprite:width() / 2
		oldSprite.y = sprite.y - oldSprite:height()
		newSprite.x = sprite:center().x - newSprite:width() / 2
		newSprite.y = sprite.y - newSprite:height()
	end

	local phase = self.phase
	if phase == Phase.FADE_IN then
		oldSprite:alpha(f32(self.passed / self.duration) * ALPHA)
		oldSprite.scale:set(f32(self.passed / self.duration))
	elseif phase == Phase.TRANSMUTING then
		oldSprite:alpha(f32(f32(TRANSMUTING_TIME - self.passed) / self.duration) * ALPHA)
		newSprite:alpha(f32(self.passed / self.duration) * ALPHA)
	elseif phase == Phase.FADE_OUT then
		newSprite:alpha((1 - f32(self.passed / self.duration)) * ALPHA)
		newSprite.scale:set(1 + f32(self.passed / self.duration))
	end

	self.passed = f32(self.passed + J.Game.elapsed)
	if self.passed > self.duration then
		if phase == Phase.FADE_IN then
			self.phase = Phase.TRANSMUTING
			self.duration = TRANSMUTING_TIME
		elseif phase == Phase.TRANSMUTING then
			self.phase = Phase.FADE_OUT
			self.duration = FADE_OUT_TIME
		elseif phase == Phase.FADE_OUT then
			self:kill()
		end
		self.passed = 0
	end
end

function Transmuting.show(ch: any, old: any, new: any)
	if not ch.sprite.visible then
		return
	end

	local sprite = Class.make(Transmuting, old, new)
	sprite.target = ch
	ch.sprite.parent:add(sprite)
end

return Transmuting
