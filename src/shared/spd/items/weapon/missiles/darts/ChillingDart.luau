-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/ChillingDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local ChillingDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.ChillingDart", TippedDart)

function ChillingDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.CHILLING_DART or 0
end

function ChillingDart:proc(attacker: any, defender: any, damage: number): number
	--when processing charged shot, only chill enemies
	if not self.processingChargedShot or attacker.alignment ~= defender.alignment then
		local Chill = J.Chill
		if J.Dungeon.level.water[defender.pos] then
			J.Buff.prolong(defender, Chill, Chill.DURATION)
		else
			J.Buff.prolong(defender, Chill, 6)
		end
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return ChillingDart
