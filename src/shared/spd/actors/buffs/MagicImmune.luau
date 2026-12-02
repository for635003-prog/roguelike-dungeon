-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/MagicImmune.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local MagicImmune = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MagicImmune", FlavourBuff)

MagicImmune.DURATION = 20

function MagicImmune:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true

	local AntiMagic = J.AntiMagic
	self._immunities:addAll(AntiMagic.RESISTS)
end

function MagicImmune:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		for _, b in target:buffs() do
			for _, immunity in self._immunities do
				if Class.extends(immunity, Class.of(b)) then
					b:detach()
					break
				end
			end
		end
		if Class.isA(target, J.Hero) then
			target:updateHT(false)
		end
		return true
	else
		return false
	end
end

function MagicImmune:detach()
	FlavourBuff.detach(self)
	if Class.isA(self.target, J.Hero) then
		self.target:updateHT(false)
	end
end

function MagicImmune:icon(): number
	return J.BuffIndicator.COMBO
end

function MagicImmune:tintIcon(icon: any)
	icon:hardlight(0, 1, 0)
end

function MagicImmune:iconFadePercent(): number
	return math.max(0, f32(f32(MagicImmune.DURATION - self:visualcooldown()) / MagicImmune.DURATION))
end

return MagicImmune
