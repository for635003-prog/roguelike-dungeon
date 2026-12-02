-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/CrackedSpyglass.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- extraLootChance() and extraLootChance(level) are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local CrackedSpyglass = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.CrackedSpyglass", Trinket)

function CrackedSpyglass:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.SPYGLASS or 0
end

function CrackedSpyglass:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function CrackedSpyglass:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		if self:buffedLvl() >= 2 then
			return Messages.get(
				self,
				"stats_desc_upgraded",
				Messages.decimalFormat("#.##", f32(100 * f32(CrackedSpyglass.extraLootChance(self:buffedLvl()) - 1)))
			)
		else
			return Messages.get(
				self,
				"stats_desc",
				Messages.decimalFormat("#.##", f32(100 * CrackedSpyglass.extraLootChance(self:buffedLvl())))
			)
		end
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Messages.decimalFormat("#.##", f32(100 * CrackedSpyglass.extraLootChance(0)))
		)
	end
end

function CrackedSpyglass.extraLootChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(CrackedSpyglass)
	end
	if (level :: number) <= -1 then
		return 0
	else
		return f32(f32(0.375) * ((level :: number) + 1))
	end
end

return CrackedSpyglass
