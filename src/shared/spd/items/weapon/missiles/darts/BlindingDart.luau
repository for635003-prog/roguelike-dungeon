-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/BlindingDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local BlindingDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.BlindingDart", TippedDart)

function BlindingDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.BLINDING_DART or 0
end

function BlindingDart:proc(attacker: any, defender: any, damage: number): number
	--when processing charged shot, only blind enemies
	if not self.processingChargedShot or attacker.alignment ~= defender.alignment then
		J.Buff.affect(defender, J.Blindness, J.Blindness.DURATION)
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return BlindingDart
