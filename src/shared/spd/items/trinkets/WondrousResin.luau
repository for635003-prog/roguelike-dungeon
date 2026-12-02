-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/WondrousResin.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's (and for
-- positiveCurseEffectChance, forcePositive is asked only then, as only the no-argument one asks).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local WondrousResin = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.WondrousResin", Trinket)

function WondrousResin:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.WONDROUS_RESIN or 0
end

function WondrousResin:upgradeEnergyCost(): number
	--6 -> 10(16) -> 15(31) -> 20(51)
	return 10 + 5 * self:level()
end

function WondrousResin:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Messages.decimalFormat("#.##", f32(100 * WondrousResin.positiveCurseEffectChance(self:buffedLvl()))),
			Messages.decimalFormat("#.##", f32(100 * WondrousResin.extraCurseEffectChance(self:buffedLvl())))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Messages.decimalFormat("#.##", f32(100 * WondrousResin.positiveCurseEffectChance(0))),
			Messages.decimalFormat("#.##", f32(100 * WondrousResin.extraCurseEffectChance(0)))
		)
	end
end

--used when bonus curse effects are being created
WondrousResin.forcePositive = false

function WondrousResin.positiveCurseEffectChance(level: number?): number
	if level == nil then
		if WondrousResin.forcePositive then
			return 1
		end
		level = Trinket.trinketLevel(WondrousResin)
	end
	if (level :: number) >= 0 then
		return f32(f32(0.25) + f32(f32(0.25) * (level :: number)))
	else
		return 0
	end
end

function WondrousResin.extraCurseEffectChance(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(WondrousResin)
	end
	if (level :: number) >= 0 then
		return f32(f32(0.125) + f32(f32(0.125) * (level :: number)))
	else
		return 0
	end
end

return WondrousResin
