-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Frost.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Frost = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Frost", FlavourBuff)

Frost.DURATION = 10

function Frost:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true

	--can't chill what's frozen!
	self._immunities:add(J.Chill)
end

function Frost:attachTo(target: any): boolean
	local Buff = J.Buff
	Buff.detach(target, J.Burning)

	if FlavourBuff.attachTo(self, target) then
		target.paralysed += 1
		Buff.detach(target, J.Chill)

		local Dungeon = J.Dungeon
		local Potion = J.Potion
		local MysteryMeat = J.MysteryMeat
		local Thief = J.Thief
		--potions don't shatter in the vault level, as hero cannot access bandolier there
		if Class.isA(target, J.Hero) and not Class.isA(Dungeon.level, J.VaultLevel) then
			local hero = target
			local freezable = Class.make(J.ArrayList)
			--does not reach inside of containers
			if not hero.belongings:lostInventory() then
				for _, i in hero.belongings.backpack.items do
					if not i.unique and (Class.isA(i, Potion) or Class.isA(i, MysteryMeat)) then
						freezable:add(i)
					end
				end
			end

			if not freezable:isEmpty() then
				local toFreeze = J.Random.element(freezable):detach(hero.belongings.backpack)
				J.GLog.w(J.Messages.capitalize(J.Messages.get(self, "freezes", toFreeze:title())))
				if Class.isA(toFreeze, Potion) then
					toFreeze:shatter(hero.pos)
				elseif Class.isA(toFreeze, MysteryMeat) then
					local carpaccio = Class.make(J.FrozenCarpaccio)
					if not carpaccio:collect(hero.belongings.backpack) then
						Dungeon.level:drop(carpaccio, target.pos).sprite:drop()
					end
				end
			end
		elseif Class.isA(target, Thief) then
			local item = target.item
			if Class.isA(item, Potion) and not item.unique then
				target.item:shatter(target.pos)
				target.item = nil
			elseif Class.isA(item, MysteryMeat) then
				target.item = Class.make(J.FrozenCarpaccio)
			end
		end

		return true
	else
		return false
	end
end

function Frost:detach()
	FlavourBuff.detach(self)
	if self.target.paralysed > 0 then
		self.target.paralysed -= 1
	end
	if J.Dungeon.level.water[self.target.pos] then
		J.Buff.prolong(self.target, J.Chill, f32(J.Chill.DURATION / 2))
	end
end

function Frost:icon(): number
	return J.BuffIndicator.FROST
end

function Frost:tintIcon(icon: any)
	icon:hardlight(0, 0.75, 1)
end

function Frost:iconFadePercent(): number
	return math.max(0, f32(f32(Frost.DURATION - self:visualcooldown()) / Frost.DURATION))
end

function Frost:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.FROZEN)
		self.target.sprite:add(State.PARALYSED)
	else
		self.target.sprite:remove(State.FROZEN)
		if self.target.paralysed <= 1 then
			self.target.sprite:remove(State.PARALYSED)
		end
	end
end

return Frost
