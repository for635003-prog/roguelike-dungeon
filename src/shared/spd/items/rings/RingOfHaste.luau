-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfHaste.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads speedMultiplier(int) and speedMultiplier(Char) are one function, told apart by the
-- argument's type (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfHaste = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfHaste", Ring)

local Haste =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfHaste$Haste", Ring.RingBuff))
RingOfHaste.Haste = Haste

function RingOfHaste:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_HASTE
	self.buffClass = Haste
end

--15% more movement speed per level
local SPD_FACTOR = f32(1.15)

-- speedMultiplier(int bonus) and speedMultiplier(Char target)
function RingOfHaste.speedMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(SPD_FACTOR, x))
	end
	return RingOfHaste.speedMultiplier(Ring.getBuffedBonus(x, Haste))
end

function RingOfHaste:buff(): any
	return Class.make(Haste, self)
end

function RingOfHaste:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfHaste.speedMultiplier(self:soloBuffedBonus()) - 1)))
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfHaste.speedMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfHaste.speedMultiplier(1) - 1)))
		)
	end
end

function RingOfHaste:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfHaste.speedMultiplier(level + 1) - 1))) .. "%"
end

return RingOfHaste
