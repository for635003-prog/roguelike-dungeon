-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/sprites/PrismaticSprite.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local MirrorSprite = J.MirrorSprite
local PrismaticSprite = Class.new("com.shatteredpixel.shatteredpixeldungeon.sprites.PrismaticSprite", MirrorSprite)

-- the prismatic tint, from Game.timeTotal (the constructor's and update()'s same lines)
local function prismaticTint(self: any)
	local interval = f32(math.fmod(J.Game.timeTotal, 9) / 3)
	self:tint(
		if interval > 2 then f32(interval - 2) else math.max(0, f32(1 - interval)),
		if interval > 1 then math.max(0, f32(2 - interval)) else interval,
		if interval > 2 then math.max(0, f32(3 - interval)) else f32(interval - 1),
		f32(0.5)
	)
end

function PrismaticSprite:init()
	MirrorSprite.init(self)
	prismaticTint(self)
end

-- updateArmor() and updateArmor(int tier): no tier reads the PrismaticImage's armTier
function PrismaticSprite:updateArmor(tier: number?)
	if tier == nil then
		self:updateArmor(self.ch.armTier)
		return
	end
	MirrorSprite.updateArmor(self, tier)
end

function PrismaticSprite:update()
	MirrorSprite.update(self)

	if self.flashTime <= 0 then
		prismaticTint(self)
	end
end

return PrismaticSprite
