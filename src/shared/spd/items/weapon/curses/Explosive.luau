-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Explosive.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowings are made on first use, by the view that asks for them (ItemSprite).
-- ExplosiveCurseBomb extends Bomb.ConjuredBomb, which the bombs package ports: the class is made
-- the first time it is asked for (Explosive.curseBomb()), not when this module loads, so the curse
-- loads before the bombs do (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Explosive = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Explosive", Enchantment)

local BLACK: any = nil
local WARM: any = nil
local HOT: any = nil

function Explosive:init()
	self.durability = 100
end

local function parentExplosive(weapon: any): any
	if
		Class.isA(weapon, J.MissileWeapon)
		and weapon.parent ~= nil
		and Class.isA(weapon.parent.enchantment, Explosive)
	then
		return weapon.parent.enchantment
	end
	return nil
end

function Explosive:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local parent = parentExplosive(weapon)
	if parent ~= nil then
		self.durability = parent.durability
	end

	--average value of 5, or 20 hits to an explosion
	local durToReduce = Jm.round(f32(J.Random.IntRange(0, 10) * self:procChanceMultiplier(attacker)))
	local currentDurability = self.durability
	self.durability -= durToReduce

	local GLog = J.GLog
	local Messages = J.Messages
	local CharSprite = J.CharSprite
	if currentDurability > 50 and self.durability <= 50 then
		attacker.sprite:showStatus(CharSprite.WARNING, Messages.get(self, "warm"))
		GLog.w(Messages.get(self, "desc_warm"))
		attacker.sprite:emitter():burst(J.SmokeParticle.FACTORY, 4)
		J.Item.updateQuickslot()
	elseif currentDurability > 10 and self.durability <= 10 then
		attacker.sprite:showStatus(CharSprite.WARNING, Messages.get(self, "hot"))
		GLog.n(Messages.get(self, "desc_hot"))
		attacker.sprite:emitter():burst(J.BlastParticle.FACTORY, 5)
		J.Item.updateQuickslot()
	elseif self.durability <= 0 then
		--explosion position is the closest adjacent cell to the defender
		-- this will be the attacker's position if they are adjacent
		local level = J.Dungeon.level
		local explosionPos = -1
		for _, i in J.PathFinder.NEIGHBOURS8 do
			if
				not level.solid[defender.pos + i]
				and (
					explosionPos == -1
					or level:trueDistance(attacker.pos, defender.pos + i)
						< level:trueDistance(attacker.pos, explosionPos)
				)
			then
				explosionPos = defender.pos + i
			end
		end
		if explosionPos == -1 then
			explosionPos = defender.pos
		end

		Class.make(Explosive.curseBomb()):explode(explosionPos)

		self.durability += 100
		J.Item.updateQuickslot()

		if Class.isA(weapon, J.MissileWeapon) then
			--the explosion damages thrown weapons
			weapon:damage(9 * weapon:durabilityPerUse())
		end
	end

	if parent ~= nil then
		parent.durability = self.durability
		self.durability = 100
	end

	return damage
end

function Explosive:merge(other: any)
	local diff = 100 - other.durability
	self.durability -= diff
	--this can make durability negative, in which case many explosions can happen in succession.
end

function Explosive:clear()
	self.durability = 100
end

function Explosive:curse(): boolean
	return true
end

function Explosive:glowing(): any
	local Glowing = J.ItemSprite.Glowing
	if self.durability > 50 then
		if BLACK == nil then
			BLACK = Class.make(Glowing, 0x000000)
		end
		return BLACK
	elseif self.durability > 10 then
		if WARM == nil then
			WARM = Class.make(Glowing, 0x000000, f32(0.5))
		end
		return WARM
	else
		if HOT == nil then
			HOT = Class.make(Glowing, 0x000000, f32(0.25))
		end
		return HOT
	end
end

function Explosive:desc(): string
	local Messages = J.Messages
	local desc = Enchantment.desc(self)
	if self.durability > 50 then
		desc ..= " " .. Messages.get(self, "desc_cool")
	elseif self.durability > 10 then
		desc ..= " " .. Messages.get(self, "desc_warm")
	else
		desc ..= " _" .. Messages.get(self, "desc_hot") .. "_"
	end
	return desc
end

local DURABILITY = "durability"

function Explosive:restoreFromBundle(bundle: any)
	self.durability = bundle:getInt(DURABILITY)
end

function Explosive:storeInBundle(bundle: any)
	bundle:put(DURABILITY, self.durability)
end

-- public static class ExplosiveCurseBomb extends Bomb.ConjuredBomb {}: made on first use (see the
-- header)
function Explosive.curseBomb(): any
	if rawget(Explosive, "ExplosiveCurseBomb") == nil then
		Explosive.ExplosiveCurseBomb = Class.new(
			"com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Explosive$ExplosiveCurseBomb",
			J.Bomb.ConjuredBomb
		)
	end
	return Explosive.ExplosiveCurseBomb
end

return Explosive
