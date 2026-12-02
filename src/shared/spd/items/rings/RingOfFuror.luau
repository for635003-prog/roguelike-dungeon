-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfFuror.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads attackSpeedMultiplier(int) and attackSpeedMultiplier(Char) are one function, told
-- apart by the argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfFuror = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfFuror", Ring)

local Furor =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfFuror$Furor", Ring.RingBuff))
RingOfFuror.Furor = Furor

function RingOfFuror:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_FUROR
	self.buffClass = Furor
end

--9.0501% more attack speed per level (almost exactly 2x speed at +7)
local SPD_FACTOR = f32(1.09051)

-- attackSpeedMultiplier(int bonus) and attackSpeedMultiplier(Char target)
function RingOfFuror.attackSpeedMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(SPD_FACTOR, x))
	end
	return RingOfFuror.attackSpeedMultiplier(Ring.getBuffedBonus(x, Furor))
end

function RingOfFuror:buff(): any
	return Class.make(Furor, self)
end

function RingOfFuror:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(RingOfFuror.attackSpeedMultiplier(self:soloBuffedBonus()) - 1))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfFuror.attackSpeedMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfFuror.attackSpeedMultiplier(1) - 1)))
		)
	end
end

function RingOfFuror:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfFuror.attackSpeedMultiplier(level + 1) - 1))) .. "%"
end

return RingOfFuror
