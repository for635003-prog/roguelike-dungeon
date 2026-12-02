-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Wayward.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Wayward = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Wayward", Enchantment)

local BLACK: any = nil

function Wayward:proc(_weapon: any, attacker: any, _defender: any, damage: number): number
	local procChance = f32(f32(1 / 4) * self:procChanceMultiplier(attacker))

	local Buff = J.Buff
	if attacker:buff(Wayward.WaywardBuff) ~= nil then
		Buff.detach(attacker, Wayward.WaywardBuff)
	elseif J.Random.Float() < procChance then
		Buff.prolong(attacker, Wayward.WaywardBuff, Wayward.WaywardBuff.DURATION)
	end

	return damage
end

function Wayward:curse(): boolean
	return true
end

function Wayward:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

-- ---------- WaywardBuff ----------

--see weapon.accuracyFactor for effect
local FlavourBuff = J.FlavourBuff
local WaywardBuff =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Wayward$WaywardBuff", FlavourBuff)
Wayward.WaywardBuff = WaywardBuff

WaywardBuff.DURATION = 10

function WaywardBuff:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function WaywardBuff:icon(): number
	return J.BuffIndicator.WEAKNESS
end

function WaywardBuff:tintIcon(icon: any)
	icon:hardlight(1, 1, 0)
end

function WaywardBuff:iconFadePercent(): number
	return math.max(0, f32((WaywardBuff.DURATION - self:visualcooldown()) / WaywardBuff.DURATION))
end

return Wayward
