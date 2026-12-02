-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfArcana.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads enchantPowerMultiplier(int) and enchantPowerMultiplier(Char) are one function, told
-- apart by the argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfArcana = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfArcana", Ring)

local Arcana =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfArcana$Arcana", Ring.RingBuff))
RingOfArcana.Arcana = Arcana

function RingOfArcana:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_ARCANA
	self.buffClass = Arcana
end

--17.5% more enchant/glyph power per level
local ENCH_FACTOR = f32(1.175)

-- enchantPowerMultiplier(int bonus) and enchantPowerMultiplier(Char target)
function RingOfArcana.enchantPowerMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(ENCH_FACTOR, x))
	end
	return RingOfArcana.enchantPowerMultiplier(Ring.getBuffedBonus(x, Arcana))
end

function RingOfArcana:buff(): any
	return Class.make(Arcana, self)
end

function RingOfArcana:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(RingOfArcana.enchantPowerMultiplier(self:soloBuffedBonus()) - 1))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfArcana.enchantPowerMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfArcana.enchantPowerMultiplier(1) - 1)))
		)
	end
end

function RingOfArcana:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfArcana.enchantPowerMultiplier(level + 1) - 1))) .. "%"
end

return RingOfArcana
