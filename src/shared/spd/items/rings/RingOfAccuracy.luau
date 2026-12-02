-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfAccuracy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads accuracyMultiplier(int) and accuracyMultiplier(Char) are one function, told apart
-- by the argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfAccuracy = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy", Ring)

local Accuracy = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfAccuracy$Accuracy", Ring.RingBuff)
)
RingOfAccuracy.Accuracy = Accuracy

function RingOfAccuracy:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_ACCURACY
	self.buffClass = Accuracy
end

--30% more accuracy per level
local ACC_FACTOR = f32(1.3)

-- accuracyMultiplier(int bonus) and accuracyMultiplier(Char target)
function RingOfAccuracy.accuracyMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(ACC_FACTOR, x))
	end
	return RingOfAccuracy.accuracyMultiplier(Ring.getBuffedBonus(x, Accuracy))
end

function RingOfAccuracy:buff(): any
	return Class.make(Accuracy, self)
end

function RingOfAccuracy:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(RingOfAccuracy.accuracyMultiplier(self:soloBuffedBonus()) - 1))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfAccuracy.accuracyMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfAccuracy.accuracyMultiplier(1) - 1)))
		)
	end
end

function RingOfAccuracy:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfAccuracy.accuracyMultiplier(level + 1) - 1))) .. "%"
end

return RingOfAccuracy
