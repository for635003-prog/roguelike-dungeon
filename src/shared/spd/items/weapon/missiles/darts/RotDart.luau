-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/RotDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Corrosion is the buff, reached by its path (the armor curse shares its name).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local RotDart = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.RotDart", TippedDart)

function RotDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.ROT_DART or 0
end

function RotDart:proc(attacker: any, defender: any, damage: number): number
	local Char = J.Char
	local Corrosion = J.get("spd/actors/buffs/Corrosion")
	local Dungeon = J.Dungeon
	--when processing charged shot, only corrode enemies
	-- the original's empty branch
	-- selene: allow(empty_if)
	if self.processingChargedShot and attacker.alignment == defender.alignment then
		--do nothing
	elseif
		defender:properties():contains(Char.Property.BOSS) or defender:properties():contains(Char.Property.MINIBOSS)
	then
		J.Buff.affect(defender, Corrosion):set(5, Dungeon.scalingDepth() // 3)
	else
		J.Buff.affect(defender, Corrosion):set(10, Dungeon.scalingDepth())
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

-- durabilityPerUse() and durabilityPerUse(level)
function RotDart:durabilityPerUse(level: number?): number
	if level == nil then
		return TippedDart.durabilityPerUse(self)
	end
	return J.Jm.f32(J.MissileWeapon.MAX_DURABILITY / 5) --always 5 uses
end

return RotDart
