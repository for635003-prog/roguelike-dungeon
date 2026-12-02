-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Grim.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Grim = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Grim", Enchantment)

local BLACK: any = nil

function Grim:proc(weapon: any, attacker: any, defender: any, damage: number): number
	if defender:isImmune(Grim) then
		return damage
	end

	local level = math.max(0, weapon:buffedLvl())

	--scales from 0 - 50% based on how low hp the enemy is, plus 0-5% per level
	local maxChance = f32(f32(0.5) + f32(f32(0.05) * level))
	maxChance = f32(maxChance * self:procChanceMultiplier(attacker))

	--we defer logic using a buff here so we can know the true final damage
	--see Char.damage
	J.Buff.affect(attacker, Grim.GrimTracker).maxChance = maxChance

	if attacker:buff(Grim.GrimTracker) ~= nil and Class.isA(attacker, J.Hero) and weapon:hasEnchant(Grim, attacker) then
		attacker:buff(Grim.GrimTracker).qualifiesForBadge = true
	end

	return damage
end

function Grim:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

-- ---------- GrimTracker ----------

local Buff = J.Buff
local GrimTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Grim$GrimTracker", Buff)
Grim.GrimTracker = GrimTracker

function GrimTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	self.maxChance = 0
	self.qualifiesForBadge = false
end

function GrimTracker:act(): boolean
	self:detach()
	return true
end

return Grim
