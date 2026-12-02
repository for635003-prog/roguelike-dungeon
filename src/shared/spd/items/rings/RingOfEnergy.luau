-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfEnergy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads rechargeSpeedMultiplier(int) and rechargeSpeedMultiplier(Char) are one function,
-- told apart by the argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfEnergy = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfEnergy", Ring)

local Energy =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfEnergy$Energy", Ring.RingBuff))
RingOfEnergy.Energy = Energy

function RingOfEnergy:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_ENERGY
	self.buffClass = Energy
end

--17.5% more recharge speed per level
local CHRG_FACTOR = f32(1.175)

-- rechargeSpeedMultiplier(int bonus) and rechargeSpeedMultiplier(Char target)
function RingOfEnergy.rechargeSpeedMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(CHRG_FACTOR, x))
	end
	return RingOfEnergy.rechargeSpeedMultiplier(Ring.getBuffedBonus(x, Energy))
end

function RingOfEnergy:buff(): any
	return Class.make(Energy, self)
end

function RingOfEnergy:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(RingOfEnergy.rechargeSpeedMultiplier(self:soloBuffedBonus()) - 1))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfEnergy.rechargeSpeedMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfEnergy.rechargeSpeedMultiplier(1) - 1)))
		)
	end
end

function RingOfEnergy:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfEnergy.rechargeSpeedMultiplier(level + 1) - 1))) .. "%"
end

return RingOfEnergy
