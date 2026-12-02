-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/AdrenalineDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local AdrenalineDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.AdrenalineDart", TippedDart)

function AdrenalineDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.ADRENALINE_DART or 0
end

function AdrenalineDart:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		if owner:attackTarget().alignment == owner.alignment then
			return 0 --does not deal damage to allies
		end
	end
	return TippedDart.damageRoll(self, owner)
end

function AdrenalineDart:proc(attacker: any, defender: any, damage: number): number
	local Buff = J.Buff
	-- the original's empty branch
	-- selene: allow(empty_if)
	if self.processingChargedShot and defender == attacker then
		--do nothing to the hero when processing charged shot
	elseif attacker.alignment == defender.alignment then
		Buff.prolong(defender, J.Adrenaline, J.Adrenaline.DURATION)
		return 0 --also skips on-hit fx like enchants for allies
	else
		Buff.prolong(defender, J.Cripple, J.Cripple.DURATION / 2)
	end

	return TippedDart.proc(self, attacker, defender, damage)
end

return AdrenalineDart
