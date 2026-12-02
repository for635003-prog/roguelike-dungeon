-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/CleansingDart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local TippedDart = J.TippedDart
local CleansingDart =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.CleansingDart", TippedDart)

function CleansingDart:init()
	TippedDart.init(self)
	self._image = J.ItemSpriteSheet.CLEANSING_DART or 0
end

function CleansingDart:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		if owner:attackTarget().alignment == owner.alignment then
			return 0 --does not deal damage to allies
		end
	end
	return TippedDart.damageRoll(self, owner)
end

function CleansingDart:proc(attacker: any, defender: any, damage: number): number
	local Buff = J.Buff
	-- the original's empty branch
	-- selene: allow(empty_if)
	if self.processingChargedShot and defender == attacker then
		--do nothing to the hero when processing charged shot
	elseif attacker.alignment == defender.alignment then
		local PotionOfCleansing = J.PotionOfCleansing
		PotionOfCleansing.cleanse(defender, J.Jm.f32(PotionOfCleansing.Cleanse.DURATION * 2))
		return 0 --also skips on-hit fx like enchants for allies
	else
		local ChampionEnemy = J.ChampionEnemy
		local ChargedShot = J.Crossbow.ChargedShot
		for _, b in defender:buffs() do
			if
				not Class.isA(b, ChampionEnemy)
				and b.type == Buff.buffType.POSITIVE
				and not Class.isA(b, ChargedShot)
			then
				b:detach()
			end
		end
		--for when cleansed effects were keeping defender alive (e.g. raging brutes)
		if not defender:isAlive() then
			defender:die(attacker)
			return TippedDart.proc(self, attacker, defender, damage)
		end
		if Class.isA(defender, J.Mob) then
			--need to delay this so damage from the dart doesn't break wandering
			local FlavourBuff = J.FlavourBuff
			local b = Class.make(FlavourBuff)
			b._actPriority = J.Actor.VFX_PRIO
			b.act = function(this: any): boolean
				if defender.state == defender.HUNTING or defender.state == defender.FLEEING then
					defender.state = defender.WANDERING
				end
				defender:beckon(J.Dungeon.level:randomDestination(defender))
				defender.sprite:showLost()
				return FlavourBuff.act(this)
			end
			b:attachTo(defender)
		end
	end
	return TippedDart.proc(self, attacker, defender, damage)
end

return CleansingDart
