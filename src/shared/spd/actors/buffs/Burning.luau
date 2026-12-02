-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Burning.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Burning implements Hero.Doom, and Buff.DOTbuff.
-- reignite(ch) and reignite(ch, duration) are one method: no duration is DURATION.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Burning = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Burning", Buff)
Class.implements(Burning, J.Hero.Doom)
Class.implements(Burning, Buff.DOTbuff)

local DURATION = 8

local LEFT = "left"
local ACTED = "acted"
local BURN = "burnIncrement"
local NEXT_DMG = "next_dmg"

function Burning:init()
	Buff.init(self)
	self.left = 0
	self.acted = false --whether the debuff has done any damage at all yet
	self.burnIncrement = 0 --for tracking burning of hero items

	self.nextHit = 0 --we pre-caulcate the incoming hit for a bit more accuracy in totalIncomingDMG()

	self.type = Buff.buffType.NEGATIVE
	self.announced = true
end

function Burning:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
	bundle:put(ACTED, self.acted)
	bundle:put(BURN, self.burnIncrement)
	bundle:put(NEXT_DMG, self.nextHit)
end

function Burning:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
	self.acted = bundle:getBoolean(ACTED)
	self.burnIncrement = bundle:getInt(BURN)
	self.nextHit = bundle:getInt(NEXT_DMG)
end

function Burning:attachTo(target: any): boolean
	Buff.detach(target, J.Chill)

	return Buff.attachTo(self, target)
end

function Burning:act(): boolean
	local target = self.target
	local Dungeon = J.Dungeon
	local Random = J.Random

	-- the original's branches, the first and the last of which detach
	-- selene: allow(if_same_then_else)
	if self.acted and Dungeon.level.water[target.pos] and not target.flying then
		self:detach()
	elseif target:isAlive() and not target:isImmune(Class.of(self)) then
		self.acted = true
		if self.nextHit == 0 then
			self.nextHit = Random.NormalIntRange(1, 3 + Dungeon.scalingDepth() // 4)
		end
		local damage = self.nextHit
		self.nextHit = Random.NormalIntRange(1, 3 + Dungeon.scalingDepth() // 4)
		Buff.detach(target, J.Chill)

		local Scroll = J.Scroll
		local MysteryMeat = J.MysteryMeat
		local FrozenCarpaccio = J.FrozenCarpaccio
		if
			Class.isA(target, J.Hero)
			and target:buff(J.TimekeepersHourglass.timeStasis) == nil
			and target:buff(J.TimeStasis) == nil
		then
			local hero = target

			hero:damage(damage, self)
			self.burnIncrement += 1

			--at 4+ turns, there is a (turns-3)/3 chance an item burns
			--...except in the vault level, as the player can't access the scroll holder there
			if Random.Int(3) < (self.burnIncrement - 3) and not Class.isA(Dungeon.level, J.VaultLevel) then
				self.burnIncrement = 0

				local burnable = Class.make(J.ArrayList)
				--does not reach inside of containers
				if not hero.belongings:lostInventory() then
					for _, i in hero.belongings.backpack.items do
						if
							not i.unique
							and (Class.isA(i, Scroll) or Class.isA(i, MysteryMeat) or Class.isA(i, FrozenCarpaccio))
						then
							burnable:add(i)
						end
					end
				end

				if not burnable:isEmpty() then
					local toBurn = Random.element(burnable):detach(hero.belongings.backpack)
					J.GLog.w(J.Messages.capitalize(J.Messages.get(self, "burnsup", toBurn:title())))
					if Class.isA(toBurn, MysteryMeat) or Class.isA(toBurn, FrozenCarpaccio) then
						local steak = Class.make(J.ChargrilledMeat)
						if not steak:collect(hero.belongings.backpack) then
							Dungeon.level:drop(steak, hero.pos).sprite:drop()
						end
					end
					J.Heap.burnFX(hero.pos)
				end
			end
		else
			target:damage(damage, self)
		end

		if Class.isA(target, J.Thief) and target.item ~= nil then
			local item = target.item
			if not item.unique and Class.isA(item, Scroll) then
				target.sprite:emitter():burst(J.ElmoParticle.FACTORY, 6)
				target.item = nil
			elseif Class.isA(item, MysteryMeat) then
				target.sprite:emitter():burst(J.ElmoParticle.FACTORY, 6)
				target.item = Class.make(J.ChargrilledMeat)
			end
		end
	else
		self:detach()
	end

	local Blob = J.Blob
	if Dungeon.level.flamable[target.pos] and Blob.volumeAt(target.pos, J.Fire) == 0 then
		J.GameScene.add(Blob.seed(target.pos, 4, J.Fire))
	end

	self:spend(J.Actor.TICK)
	self.left = f32(self.left - J.Actor.TICK)

	if self.left <= 0 or (Dungeon.level.water[target.pos] and not target.flying) then
		self:detach()
	end

	target.needsIncomingDOTUpdate = true

	return true
end

function Burning:detach()
	self.target.needsIncomingDOTUpdate = true
	Buff.detach(self)
end

function Burning:reignite(ch: any, duration: number?)
	if duration == nil then
		duration = DURATION
	end
	local d: number = duration :: number
	if ch:isImmune(Burning) then
		if ch:glyphLevel(J.Brimstone) >= 0 then
			--generate avg of 1 shield per turn per 50% boost, to a max of 4x boost
			local shieldChance = f32(2 * f32(J.Armor.Glyph.genericProcChanceMultiplier(ch) - 1))
			local shieldCap = Jm.round(f32(shieldChance * 4))
			local shieldGain = Jm.toInt(shieldChance)
			if J.Random.Float() < f32(math.fmod(shieldChance, 1)) then
				shieldGain += 1
			end
			if shieldCap > 0 and shieldGain > 0 then
				local barrier = Buff.affect(ch, J.Barrier)
				if barrier:shielding() < shieldCap then
					barrier:incShield(math.min(shieldGain, shieldCap - barrier:shielding()))
				end
			end
		end
	end
	if self.left < d then
		self.left = d
		ch.needsIncomingDOTUpdate = true
	end
	self.acted = false
end

function Burning:extend(duration: number)
	self.left = f32(self.left + duration)
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Burning:icon(): number
	return J.BuffIndicator.FIRE
end

function Burning:iconFadePercent(): number
	return math.max(0, f32(f32(DURATION - self.left) / DURATION))
end

function Burning:iconTextDisplay(): string
	return tostring(Jm.toInt(self.left))
end

function Burning:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.BURNING)
	else
		self.target.sprite:remove(J.CharSprite.State.BURNING)
	end
end

function Burning:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self.left))
end

function Burning:onDeath()
	J.Badges.validateDeathFromFire()

	J.Dungeon.fail(self)
	J.GLog.n(J.Messages.get(self, "ondeath"))
end

function Burning:totalIncomingDMG(): number
	local Dungeon = J.Dungeon
	if self.nextHit == 0 then
		self.nextHit = J.Random.NormalIntRange(1, 3 + Dungeon.scalingDepth() // 4)
	end
	local avgDmg = f32(2 + f32(Dungeon.scalingDepth() / 8))
	-- Math.ceil gives a double: the rest of the sum is in doubles
	return Jm.round(self.nextHit + math.ceil(f32(self.left - 1)) * avgDmg)
end

return Burning
