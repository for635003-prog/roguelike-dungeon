-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/PoisonDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local PoisonDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.PoisonDart", TippedDart)

function PoisonDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.POISON_DART or 0
end

function PoisonDart:proc(attacker: any, defender: any, damage: number): number
	--when processing charged shot, only poison enemies
	if not self.processingChargedShot or attacker.alignment ~= defender.alignment then
		J.Buff.affect(defender, J.Poison):set(4 + J.Dungeon.scalingDepth() // 2)
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return PoisonDart
