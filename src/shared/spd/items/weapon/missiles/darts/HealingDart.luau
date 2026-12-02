-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/HealingDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local TippedDart = J.TippedDart
local HealingDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.HealingDart", TippedDart)

function HealingDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.HEALING_DART or 0
	self.usesTargeting = false --you never want to throw this at an enemy
end

function HealingDart:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		if owner:attackTarget().alignment == owner.alignment then
			return 0 --does not deal damage to allies
		end
	end
	return TippedDart.damageRoll(self, owner)
end

function HealingDart:proc(attacker: any, defender: any, damage: number): number
	--do nothing to the hero or enemies when processing charged shot
	if self.processingChargedShot and (defender == attacker or attacker.alignment ~= defender.alignment) then
		return TippedDart.proc(self, attacker, defender, damage)
	end

	--heals 30 hp at base, scaling with enemy HT
	J.PotionOfHealing.cure(defender)
	J.Buff.affect(defender, J.Healing):setHeal(Jm.toInt(Jm.f32(Jm.f32(0.5) * defender.HT + 30)), Jm.f32(0.25), 0)
	--also skips on-hit fx like enchants for allies
	if attacker.alignment == defender.alignment then
		return 0
	end
	return TippedDart.proc(self, attacker, defender, damage)
end

return HealingDart
