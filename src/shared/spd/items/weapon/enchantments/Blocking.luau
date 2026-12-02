-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Blocking.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Blocking = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blocking", Enchantment)

local BLUE: any = nil

function Blocking:proc(weapon: any, attacker: any, _defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 10%
	-- lvl 1 ~ 12%
	-- lvl 2 ~ 14%
	local procChance = f32(f32((level + 4) / (level + 40)) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local b = J.Buff.affect(attacker, Blocking.BlockBuff)
		local shield = Jm.round(f32(powerMulti * (2 + weapon:buffedLvl())))
		b:setShield(shield)
		attacker.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, string.format("%d", shield), J.FloatingText.SHIELDING)
		local Speck = J.Speck
		attacker.sprite:emitter():burst(Speck.factory(Speck.LIGHT), 5)
	end

	return damage
end

function Blocking:glowing(): any
	if BLUE == nil then
		BLUE = Class.make(J.ItemSprite.Glowing, 0x0000FF)
	end
	return BLUE
end

-- ---------- BlockBuff ----------

local ShieldBuff = J.ShieldBuff
local BlockBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Blocking$BlockBuff", ShieldBuff)
Blocking.BlockBuff = BlockBuff

function BlockBuff:init()
	ShieldBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.shieldUsePriority = 2

	self.left = 5
end

function BlockBuff:act(): boolean
	self.left = f32(self.left - J.HoldFast.buffDecayFactor(self.target))
	if self.left <= 0 then
		self:detach()
	else
		self:spend(J.Actor.TICK)
	end
	return true
end

function BlockBuff:setShield(shield: number)
	ShieldBuff.setShield(self, shield)
	self.left = 5
end

function BlockBuff:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.SHIELDED)
	elseif self.target:buff(J.Barrier) == nil then
		self.target.sprite:remove(State.SHIELDED)
	end
end

function BlockBuff:icon(): number
	return J.BuffIndicator.ARMOR
end

function BlockBuff:tintIcon(icon: any)
	icon:hardlight(f32(0.5), 1, 2)
end

function BlockBuff:iconFadePercent(): number
	return math.max(0, f32(f32(5 - self.left) / 5))
end

function BlockBuff:iconTextDisplay(): string
	return string.format("%d", Jm.toInt(self.left))
end

function BlockBuff:desc(): string
	return J.Messages.get(self, "desc", self:shielding(), self:dispTurns(self.left))
end

BlockBuff.LEFT = "left"

function BlockBuff:storeInBundle(bundle: any)
	ShieldBuff.storeInBundle(self, bundle)
	bundle:put(BlockBuff.LEFT, self.left)
end

function BlockBuff:restoreFromBundle(bundle: any)
	ShieldBuff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(BlockBuff.LEFT)
end

return Blocking
