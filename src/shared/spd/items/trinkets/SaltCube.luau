-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/trinkets/SaltCube.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each hook's two overloads are one function: no level is the held trinket's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Trinket = J.Trinket
local SaltCube = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.trinkets.SaltCube", Trinket)

function SaltCube:init()
	Trinket.init(self)
	self._image = J.ItemSpriteSheet.SALT_CUBE or 0
end

function SaltCube:upgradeEnergyCost(): number
	--6 -> 6(12) -> 8(20) -> 10(30)
	return 6 + 2 * self:level()
end

function SaltCube:statsDesc(): string
	local Messages = J.Messages
	if self:isIdentified() then
		return Messages.get(
			self,
			"stats_desc",
			Messages.decimalFormat("#.##", f32(100 * f32(f32(1 / SaltCube.hungerGainMultiplier(self:buffedLvl())) - 1))),
			Messages.decimalFormat("#.##", f32(100 * f32(1 - SaltCube.healthRegenMultiplier(self:buffedLvl()))))
		)
	else
		return Messages.get(
			self,
			"typical_stats_desc",
			Messages.decimalFormat("#.##", f32(100 * f32(f32(1 / SaltCube.hungerGainMultiplier(0)) - 1))),
			Messages.decimalFormat("#.##", f32(100 * f32(1 - SaltCube.healthRegenMultiplier(0))))
		)
	end
end

function SaltCube.hungerGainMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(SaltCube)
	end
	if level == -1 then
		return 1
	else
		return f32(1 / f32(1 + f32(f32(0.25) * ((level :: number) + 1))))
	end
end

function SaltCube.healthRegenMultiplier(level: number?): number
	if level == nil then
		level = Trinket.trinketLevel(SaltCube)
	end
	if level == 0 then
		return f32(0.84)
	elseif level == 1 then
		return f32(0.73)
	elseif level == 2 then
		return f32(0.66)
	elseif level == 3 then
		return f32(0.6)
	else -- case -1: default:
		return 1
	end
end

return SaltCube
