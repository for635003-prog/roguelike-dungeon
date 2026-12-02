-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfEvasion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads evasionMultiplier(int) and evasionMultiplier(Char) are one function, told apart by
-- the argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfEvasion = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfEvasion", Ring)

local Evasion =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfEvasion$Evasion", Ring.RingBuff))
RingOfEvasion.Evasion = Evasion

function RingOfEvasion:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_EVASION
	self.buffClass = Evasion
end

--12.5% more evasion per level
local EVA_FACTOR = f32(1.125)

-- evasionMultiplier(int bonus) and evasionMultiplier(Char target)
function RingOfEvasion.evasionMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(EVA_FACTOR, x))
	end
	return RingOfEvasion.evasionMultiplier(Ring.getBuffedBonus(x, Evasion))
end

function RingOfEvasion:buff(): any
	return Class.make(Evasion, self)
end

function RingOfEvasion:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfEvasion.evasionMultiplier(self:soloBuffedBonus()) - 1)))
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfEvasion.evasionMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfEvasion.evasionMultiplier(1) - 1)))
		)
	end
end

function RingOfEvasion:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfEvasion.evasionMultiplier(level + 1) - 1))) .. "%"
end

return RingOfEvasion
