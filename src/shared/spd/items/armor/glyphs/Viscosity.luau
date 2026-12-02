-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Viscosity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Viscosity = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Viscosity", Glyph)

local PURPLE: any = nil

function Viscosity:proc(armor: any, _attacker: any, defender: any, damage: number): number
	--we use a tracker so that this glyph can apply after armor
	J.Buff.affect(defender, Viscosity.ViscosityTracker).level = armor:buffedLvl()

	return damage
end

function Viscosity:glowing(): any
	if PURPLE == nil then
		PURPLE = Class.make(J.ItemSprite.Glowing, 0x8844CC)
	end
	return PURPLE
end

-- ---------- ViscosityTracker ----------

local Buff = J.Buff
local ViscosityTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Viscosity$ViscosityTracker", Buff)
Viscosity.ViscosityTracker = ViscosityTracker

function ViscosityTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.level = 0
end

function ViscosityTracker:deferDamage(dmg: number): number
	--account for icon stomach (just skip the glyph)
	if self.target:buff(J.Talent.WarriorFoodImmunity) ~= nil then
		return dmg
	end

	local level = math.max(0, self.level)

	-- lvl 0 - 25%
	-- lvl 1 - 40%
	-- lvl 2 - 50%
	local percent = f32((level + 1) / f32(level + 4))
	percent = f32(percent * Glyph.genericProcChanceMultiplier(self.target))

	local amount
	if percent > 1 then
		dmg = Jm.round(f32(dmg / percent))
		amount = dmg
	else
		amount = Jm.toInt(math.ceil(f32(dmg * percent)))
	end

	if amount > 0 then
		local deferred = J.Buff.affect(self.target, Viscosity.DeferedDamage)
		deferred:extend(amount)

		self.target.sprite:showStatus(J.CharSprite.WARNING, J.Messages.get(Viscosity, "deferred", amount))
	end

	return dmg - amount
end

function ViscosityTracker:act(): boolean
	self:detach()
	return true
end

-- ---------- DeferedDamage ----------

local DeferedDamage =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Viscosity$DeferedDamage", Buff)
Class.implements(DeferedDamage, Buff.DOTbuff)
Viscosity.DeferedDamage = DeferedDamage

function DeferedDamage:init()
	Buff.init(self)
	self.type = Buff.buffType.NEGATIVE

	self.damage = 0
end

local DAMAGE = "damage"

function DeferedDamage:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(DAMAGE, self.damage)
end

function DeferedDamage:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.damage = bundle:getInt(DAMAGE)
end

function DeferedDamage:extend(damage: number)
	if self.damage == 0 then
		--wait 1 turn before damaging if this is freshly applied
		self:postpone(J.Actor.TICK)
	end
	-- int += float: Java's compound assignment narrows back to int
	self.damage = Jm.toInt(f32(self.damage + damage))
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function DeferedDamage:icon(): number
	return J.BuffIndicator.DEFERRED
end

function DeferedDamage:iconTextDisplay(): string
	return tostring(self.damage)
end

function DeferedDamage:act(): boolean
	local target = self.target
	if target:isAlive() then
		local damageThisTick = math.max(1, Jm.toInt(f32(self.damage * f32(0.1))))
		target:damage(damageThisTick, self)
		local Dungeon = J.Dungeon
		if target == Dungeon.hero and not target:isAlive() then
			J.Badges.validateDeathFromFriendlyMagic()

			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(self, "ondeath"))
		end
		self:spend(J.Actor.TICK)

		self.damage -= damageThisTick
		if self.damage <= 0 then
			self:detach()
		end
	else
		self:detach()
	end

	target.needsIncomingDOTUpdate = true
	return true
end

function DeferedDamage:detach()
	self.target.needsIncomingDOTUpdate = true
	Buff.detach(self)
end

function DeferedDamage:desc(): string
	return J.Messages.get(self, "desc", self.damage)
end

function DeferedDamage:totalIncomingDMG(): number
	return self.damage
end

return Viscosity
