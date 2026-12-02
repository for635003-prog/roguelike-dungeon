-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfMight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads strengthBonus(int)/(Char) and HTMultiplier(int)/(Char) are one function each, told
-- apart by the argument's type; level() and level(int) are Item's one method, so the override reads
-- with no argument and sets with one (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfMight = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfMight", Ring)

local Might =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfMight$Might", Ring.RingBuff))
RingOfMight.Might = Might

function RingOfMight:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_MIGHT
	self.buffClass = Might
end

--1 extra STR per level. Scales linearly!
local STR_FACTOR = 1

-- strengthBonus(int bonus), and strengthBonus(Char target):
--regular bonus, not buffed bonus. Strength is not affect by temp levels
function RingOfMight.strengthBonus(x: any): number
	if type(x) == "number" then
		return Jm.toInt(f32(STR_FACTOR * x))
	end
	return RingOfMight.strengthBonus(Ring.getBonus(x, Might))
end

--5% more max HP per level.
local HT_FACTOR = f32(1.05)

-- HTMultiplier(int bonus) and HTMultiplier(Char target)
function RingOfMight.HTMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(HT_FACTOR, x))
	end
	return RingOfMight.HTMultiplier(Ring.getBuffedBonus(x, Might))
end

function RingOfMight:buff(): any
	return Class.make(Might, self)
end

function RingOfMight:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			RingOfMight.strengthBonus(self:soloBonus()),
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfMight.HTMultiplier(self:soloBuffedBonus()) - 1)))
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				RingOfMight.strengthBonus(Ring.getBonus(Dungeon.hero, Might)),
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(RingOfMight.HTMultiplier(self:combinedBuffedBonus(Dungeon.hero)) - 1))
				)
			)
		end
		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			RingOfMight.strengthBonus(1),
			Messages.decimalFormat("#.##", f32(100 * f32(RingOfMight.HTMultiplier(1) - 1)))
		)
	end
end

function RingOfMight:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return tostring(RingOfMight.strengthBonus(level + 1))
end

function RingOfMight:upgradeStat2(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(RingOfMight.HTMultiplier(level + 1) - 1))) .. "%"
end

--*** logic for tracking changes in max HP ***

function RingOfMight:doEquip(hero: any): boolean
	if Ring.doEquip(self, hero) then
		hero:updateHT(false)
		return true
	else
		return false
	end
end

function RingOfMight:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if Ring.doUnequip(self, hero, collect, single) then
		hero:updateHT(false)
		return true
	else
		return false
	end
end

-- upgrade(), and upgrade(n) for n upgrades (each through this override, as Item's loop calls it)
function RingOfMight:upgrade(n: any?): any
	if type(n) == "number" then
		return Ring.upgrade(self, n)
	end
	Ring.upgrade(self)
	self:updateTargetHT()
	return self
end

-- level() reads; level(value) sets
function RingOfMight:level(value: number?): any
	if value == nil then
		return Ring.level(self)
	end
	Ring.level(self, value)
	self:updateTargetHT()
	return self
end

function RingOfMight:updateTargetHT()
	if self._buff ~= nil and Class.isA(self._buff.target, J.Hero) then
		self._buff.target:updateHT(false)
	end
end

return RingOfMight
