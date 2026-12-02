-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/ShadowBox.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local NinePatch = J.NinePatch
local ShadowBox = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.ShadowBox", NinePatch)

ShadowBox.SIZE = 16

function ShadowBox:init()
	NinePatch.init(self, J.Assets.Interfaces.SHADOW, 1)

	-- If this is the first time the texture is generated, set the filtering
	local SmartTexture = J.SmartTexture
	if self.texture.id == -1 then
		self.texture:filter(SmartTexture.LINEAR, SmartTexture.LINEAR)
	end

	self.scale:set(ShadowBox.SIZE, ShadowBox.SIZE)
end

function ShadowBox:size(width: number, height: number)
	NinePatch.size(self, width / ShadowBox.SIZE, height / ShadowBox.SIZE)
end

function ShadowBox:boxRect(x: number, y: number, width: number, height: number)
	local SIZE = ShadowBox.SIZE
	self.x = x - SIZE
	self.y = y - SIZE
	self:size(width + SIZE * 2, height + SIZE * 2)
end

return ShadowBox
