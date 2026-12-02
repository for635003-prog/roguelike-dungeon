-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/EnhancedRings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local EnhancedRings = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.EnhancedRings", FlavourBuff)

function EnhancedRings:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function EnhancedRings:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		if target == J.Dungeon.hero then
			target:updateHT(false)
		end
		return true
	end
	return false
end

function EnhancedRings:detach()
	FlavourBuff.detach(self)
	if self.target == J.Dungeon.hero then
		self.target:updateHT(false)
	end
end

function EnhancedRings:icon(): number
	return J.BuffIndicator.UPGRADE
end

function EnhancedRings:tintIcon(icon: any)
	icon:hardlight(0, 1, 0)
end

function EnhancedRings:iconFadePercent(): number
	local max = 3 * J.Dungeon.hero:pointsInTalent(J.Talent.ENHANCED_RINGS)
	return math.max(0, f32(f32(max - self:visualcooldown()) / max))
end

return EnhancedRings
