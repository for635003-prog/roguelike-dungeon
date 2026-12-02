-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfTenacity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads maxDamageMultiplier(int)/(Char) and effectiveDamageMultiplier(int, float)/(Char)
-- are one function each, told apart by the first argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfTenacity = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfTenacity", Ring)

local Tenacity = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfTenacity$Tenacity", Ring.RingBuff)
)
RingOfTenacity.Tenacity = Tenacity

function RingOfTenacity:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_TENACITY
	self.buffClass = Tenacity
end

--damage taken is reduced by up to 15% per level
local MAX_DMG_FACTOR = f32(0.85)

-- maxDamageMultiplier(int bonus) and maxDamageMultiplier(Char target)
function RingOfTenacity.maxDamageMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(MAX_DMG_FACTOR, x))
	end
	return RingOfTenacity.maxDamageMultiplier(Ring.getBuffedBonus(x, Tenacity))
end

-- effectiveDamageMultiplier(int bonus, float HPPercent) and effectiveDamageMultiplier(Char target)
function RingOfTenacity.effectiveDamageMultiplier(x: any, HPPercent: number?): number
	if type(x) == "number" then
		return f32(math.pow(MAX_DMG_FACTOR, f32(x * (HPPercent :: number))))
	end
	local target = x
	local missingHPPercent = f32((target.HT - target.HP) / target.HT)
	return RingOfTenacity.effectiveDamageMultiplier(Ring.getBuffedBonus(target, Tenacity), missingHPPercent)
end

function RingOfTenacity:buff(): any
	return Class.make(Tenacity, self)
end

function RingOfTenacity:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(1 - RingOfTenacity.maxDamageMultiplier(self:soloBuffedBonus())))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(1 - RingOfTenacity.maxDamageMultiplier(self:combinedBuffedBonus(Dungeon.hero))))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(1 - RingOfTenacity.maxDamageMultiplier(1))))
		)
	end
end

function RingOfTenacity:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(1 - RingOfTenacity.maxDamageMultiplier(level + 1)))) .. "%"
end

return RingOfTenacity
