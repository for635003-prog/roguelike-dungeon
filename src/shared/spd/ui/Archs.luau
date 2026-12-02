-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Archs.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local Archs = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Archs", Component)

local SCROLL_SPEED = 20

local offsB = 0
local offsF = 0

function Archs:init()
	Component.init(self)
	self.reversed = false
end

function Archs:createChildren()
	local SkinnedBlock, Assets = J.SkinnedBlock, J.Assets
	self.arcsBg = Class.make(SkinnedBlock, 1, 1, Assets.Interfaces.ARCS_BG)
	self.arcsBg.autoAdjust = true
	self.arcsBg:offsetTo(0, offsB)
	self:add(self.arcsBg)

	self.arcsFg = Class.make(SkinnedBlock, 1, 1, Assets.Interfaces.ARCS_FG)
	self.arcsFg.autoAdjust = true
	self.arcsFg:offsetTo(0, offsF)
	self:add(self.arcsFg)

	self.darkness =
		Class.make(J.Image, J.TextureCache.createGradient(0x00000000, 0x22000000, 0x55000000, 0x99000000, 0xEE000000))
	self.darkness.angle = 90
	self:add(self.darkness)
end

function Archs:layout()
	local width, height = self._width, self._height
	local arcsBg, arcsFg, darkness = self.arcsBg, self.arcsFg, self.darkness
	arcsBg:size(width, height)
	arcsBg:offset(arcsBg._texture.width // 4 - math.fmod(width, arcsBg._texture.width) / 2, 0)

	arcsFg:size(width, height)
	arcsFg:offset(arcsFg._texture.width // 4 - math.fmod(width, arcsFg._texture.width) / 2, 0)

	darkness.x = width
	darkness.scale.x = height / 5
	darkness.scale.y = width
end

function Archs:update()
	Component.update(self)

	local shift = f32(J.Game.elapsed * SCROLL_SPEED)
	if self.reversed then
		shift = -shift
	end

	self.arcsBg:offset(0, shift)
	self.arcsFg:offset(0, shift * 2)

	offsB = self.arcsBg:offsetY()
	offsF = self.arcsFg:offsetY()
end

return Archs
