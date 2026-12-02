-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfSharpshooting.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads levelDamageBonus(int)/(Char) and durabilityMultiplier(int)/(Char) are one function
-- each, told apart by the argument's type (docs/PORTING.md section 3). The combined stats read
-- RingOfMight's bonus, as the original's do.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfSharpshooting = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfSharpshooting", Ring)

local Aim = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfSharpshooting$Aim", Ring.RingBuff)
)
RingOfSharpshooting.Aim = Aim

function RingOfSharpshooting:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_SHARPSHOOT
	self.buffClass = Aim
end

--1 extra thrown weapon lvl of damage per level. Scales linearly!
local LVL_FACTOR = 1

-- levelDamageBonus(int bonus) and levelDamageBonus(Char target)
function RingOfSharpshooting.levelDamageBonus(x: any): number
	if type(x) == "number" then
		return Jm.toInt(f32(LVL_FACTOR * x))
	end
	return RingOfSharpshooting.levelDamageBonus(Ring.getBuffedBonus(x, Aim))
end

--25% extra thrown weapon durability per level
local DUR_FACTOR = f32(1.25)

-- durabilityMultiplier(int bonus) and durabilityMultiplier(Char target)
function RingOfSharpshooting.durabilityMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(DUR_FACTOR, x))
	end
	return RingOfSharpshooting.durabilityMultiplier(Ring.getBonus(x, Aim))
end

function RingOfSharpshooting:buff(): any
	return Class.make(Aim, self)
end

function RingOfSharpshooting:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			RingOfSharpshooting.levelDamageBonus(self:soloBonus()),
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(RingOfSharpshooting.durabilityMultiplier(self:soloBuffedBonus()) - 1))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				RingOfSharpshooting.levelDamageBonus(Ring.getBonus(Dungeon.hero, J.RingOfMight.Might)),
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfSharpshooting.durabilityMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end
		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			RingOfSharpshooting.levelDamageBonus(1),
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfSharpshooting.durabilityMultiplier(1) - 1)))
		)
	end
end

function RingOfSharpshooting:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return tostring(RingOfSharpshooting.levelDamageBonus(level + 1))
end

function RingOfSharpshooting:upgradeStat2(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfSharpshooting.durabilityMultiplier(level + 1) - 1)))
		.. "%"
end

return RingOfSharpshooting
