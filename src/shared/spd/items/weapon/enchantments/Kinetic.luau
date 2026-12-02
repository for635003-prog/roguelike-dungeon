-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Kinetic.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Kinetic = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Kinetic", Enchantment)

local YELLOW: any = nil

function Kinetic:proc(_weapon: any, attacker: any, _defender: any, damage: number): number
	local conservedDamage = 0
	if attacker:buff(Kinetic.ConservedDamage) ~= nil then
		conservedDamage = attacker:buff(Kinetic.ConservedDamage):damageBonus()
	end

	--use a tracker so that we can know the true final damage
	J.Buff.affect(attacker, Kinetic.KineticTracker).conservedDamage = conservedDamage

	return damage + conservedDamage
end

function Kinetic:glowing(): any
	if YELLOW == nil then
		YELLOW = Class.make(J.ItemSprite.Glowing, 0xFFFF00)
	end
	return YELLOW
end

-- ---------- KineticTracker ----------

local Buff = J.Buff
local P = "com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Kinetic$"

local KineticTracker = Class.new(P .. "KineticTracker", Buff)
Kinetic.KineticTracker = KineticTracker

function KineticTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.conservedDamage = 0
end

function KineticTracker:act(): boolean
	self:detach()
	return true
end

-- ---------- ConservedDamage ----------

local ConservedDamage = Class.new(P .. "ConservedDamage", Buff)
Kinetic.ConservedDamage = ConservedDamage

function ConservedDamage:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.preservedDamage = 0
end

function ConservedDamage:icon(): number
	return J.BuffIndicator.WEAPON
end

function ConservedDamage:tintIcon(icon: any)
	if self.preservedDamage >= 10 then
		icon:hardlight(1, 0, 0)
	elseif self.preservedDamage >= 5 then
		icon:hardlight(1, f32(1 - f32(f32(self.preservedDamage - 5) * f32(0.2))), 0)
	else
		icon:hardlight(1, 1, f32(1 - f32(self.preservedDamage * f32(0.2))))
	end
end

function ConservedDamage:iconTextDisplay(): string
	return string.format("%d", self:damageBonus())
end

function ConservedDamage:setBonus(bonus: number)
	self.preservedDamage = bonus
end

function ConservedDamage:damageBonus(): number
	return Jm.toInt(math.ceil(self.preservedDamage))
end

function ConservedDamage:act(): boolean
	self.preservedDamage = f32(self.preservedDamage - math.max(f32(self.preservedDamage * f32(0.025)), f32(0.1)))
	if self.preservedDamage <= 0 then
		self:detach()
	end

	self:spend(J.Actor.TICK)
	return true
end

function ConservedDamage:delay(value: number)
	self:spend(value)
end

function ConservedDamage:desc(): string
	return J.Messages.get(self, "desc", self:damageBonus())
end

local PRESERVED_DAMAGE = "preserve_damage"

function ConservedDamage:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(PRESERVED_DAMAGE, self.preservedDamage)
end

function ConservedDamage:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	if bundle:contains(PRESERVED_DAMAGE) then
		self.preservedDamage = bundle:getFloat(PRESERVED_DAMAGE)
	else
		self.preservedDamage = f32(self:cooldown() / 10)
		self:spend(self:cooldown())
	end
end

return Kinetic
