-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/rings/RingOfElements.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The overloads elementalPowerMultiplier(int)/(Char) are one function, told apart by the argument's
-- type (docs/PORTING.md section 3). RESISTS is filled by the static initializer; the buff Corrosion
-- shares its simple name with an armor curse and is reached by its path. Java's HashSet of classes
-- iterates in identity-hash order, this one in the order of the adds: resist() gives the same
-- factor whichever class matches first.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Ring = J.Ring
local RingOfElements = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfElements", Ring)

local Resistance = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.rings.RingOfElements$Resistance", Ring.RingBuff)
)
RingOfElements.Resistance = Resistance

function RingOfElements:init()
	Ring.init(self)
	self.icon = J.ItemSpriteSheet.Icons.RING_ELEMENTS
	self.buffClass = Resistance
end

--'elemental' effects are 17.5% weaker per level
local RESIST_FACTOR = f32(0.825)

-- elementalPowerMultiplier(int bonus) and elementalPowerMultiplier(Char target)
function RingOfElements.elementalPowerMultiplier(x: any): number
	if type(x) == "number" then
		return f32(math.pow(RESIST_FACTOR, x))
	end
	return RingOfElements.elementalPowerMultiplier(Ring.getBuffedBonus(x, Resistance))
end

function RingOfElements:buff(): any
	return Class.make(Resistance, self)
end

function RingOfElements:statsInfo(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self:isIdentified() then
		local info = Messages.get(
			self,
			"stats",
			Messages.decimalFormat(
				"#.##",
				f32(100 * f32(1 - RingOfElements.elementalPowerMultiplier(self:soloBuffedBonus())))
			)
		)

		if self:isEquipped(Dungeon.hero) and self:soloBuffedBonus() ~= self:combinedBuffedBonus(Dungeon.hero) then
			info ..= "\n\n" .. Messages.get(
				self,
				"combined_stats",
				Messages.decimalFormat(
					"#.##",
					f32(100 * f32(1 - RingOfElements.elementalPowerMultiplier(self:combinedBuffedBonus(Dungeon.hero))))
				)
			)
		end

		return info
	else
		return Messages.get(
			self,
			"typical_stats",
			Messages.decimalFormat("#.##", f32(100 * f32(1 - RingOfElements.elementalPowerMultiplier(1))))
		)
	end
end

function RingOfElements:upgradeStat1(level: number): string?
	if self.cursed and self.cursedKnown then
		level = math.min(-1, level - 3)
	end
	return J.Messages.decimalFormat("#.##", f32(100 * f32(1 - RingOfElements.elementalPowerMultiplier(level + 1))))
		.. "%"
end

RingOfElements.RESISTS = nil :: any

function RingOfElements.__clinit()
	local RESISTS = Class.make(J.HashSet)
	RingOfElements.RESISTS = RESISTS
	RESISTS:add(J.Burning)
	RESISTS:add(J.Chill)
	RESISTS:add(J.Frost)
	RESISTS:add(J.Ooze)
	RESISTS:add(J.Paralysis)
	RESISTS:add(J.Poison)
	RESISTS:add(J.get("spd/actors/buffs/Corrosion"))

	RESISTS:add(J.ToxicGas)
	RESISTS:add(J.Electricity)

	RESISTS:addAll(J.AntiMagic.RESISTS)
end

function RingOfElements.resist(target: any, effect: any): number
	local factor = RingOfElements.elementalPowerMultiplier(target)
	if factor == 1 then
		return 1
	end

	for _, c in RingOfElements.RESISTS do
		if Class.extends(effect, c) then
			return factor
		end
	end

	return 1
end

return RingOfElements
