-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Vorpal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Vorpal = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Vorpal", Enchantment)

local RED: any = nil

function Vorpal:proc(_weapon: any, attacker: any, defender: any, damage: number): number
	if defender:isImmune(J.Bleeding) then
		return damage
	end

	--flat 25% proc chance, effect scales with damage dealt
	local procChance = f32(f32(1 / 4) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		--we use a buff to track so we can know the final dmg
		J.Buff.affect(attacker, Vorpal.VorpalTracker).powerMulti = powerMulti
	end

	return damage
end

-- ---------- VorpalTracker ----------

local Buff = J.Buff
local VorpalTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Vorpal$VorpalTracker", Buff)
Vorpal.VorpalTracker = VorpalTracker

function VorpalTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.powerMulti = 0
end

function VorpalTracker:act(): boolean
	self:detach()
	return true
end

function Vorpal:glowing(): any
	if RED == nil then
		RED = Class.make(J.ItemSprite.Glowing, 0xAA6666)
	end
	return RED
end

return Vorpal
