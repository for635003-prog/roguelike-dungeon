-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Recharging.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Recharging = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Recharging", FlavourBuff)

Recharging.DURATION = 30

function Recharging:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function Recharging:icon(): number
	return J.BuffIndicator.RECHARGING
end

function Recharging:tintIcon(icon: any)
	icon:hardlight(1, 1, 0)
end

function Recharging:iconFadePercent(): number
	return math.max(0, f32(f32(Recharging.DURATION - self:visualcooldown()) / Recharging.DURATION))
end

-- want to process partial turns for this buff, and not count it when it's expiring.
-- firstly, if this buff has half a turn left, should give out half the benefit.
-- secondly, recall that buffs execute in random order, so this can cause a problem where we can't simply check
-- if this buff is still attached, must instead directly check its remaining time, and act accordingly.
-- otherwise this causes inconsistent behaviour where this may detach before, or after, a wand charger acts.
function Recharging:remainder(): number
	return math.min(1, self:cooldown())
end

return Recharging
