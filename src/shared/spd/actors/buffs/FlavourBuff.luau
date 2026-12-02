-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/FlavourBuff.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- buff whose only internal logic is to wait and detach after a time.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local FlavourBuff = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.FlavourBuff", Buff)

function FlavourBuff:act(): boolean
	self:detach()
	return true
end

function FlavourBuff:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns())
end

-- flavour buffs can all just rely on cooldown(); dispTurns(input) is Buff's
function FlavourBuff:dispTurns(input: number?): string
	return Buff.dispTurns(self, if input ~= nil then input else self:visualcooldown())
end

function FlavourBuff:iconTextDisplay(): string
	return tostring(J.Jm.toInt(self:visualcooldown()))
end

return FlavourBuff
