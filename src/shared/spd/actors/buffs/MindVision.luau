-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/MindVision.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local MindVision = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MindVision", FlavourBuff)

MindVision.DURATION = 20

function MindVision:init()
	FlavourBuff.init(self)
	self.distance = 2
	self.type = J.Buff.buffType.POSITIVE
end

function MindVision:icon(): number
	return J.BuffIndicator.MIND_VISION
end

function MindVision:iconFadePercent(): number
	return math.max(0, f32(f32(MindVision.DURATION - self:visualcooldown()) / MindVision.DURATION))
end

function MindVision:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

return MindVision
