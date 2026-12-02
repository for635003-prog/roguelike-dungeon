-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/enchantments/Eldritch.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Eldritch = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.enchantments.Eldritch", Enchantment)

local GREY: any = nil

function Eldritch:proc(weapon: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, weapon:buffedLvl())

	-- lvl 0 - 25%
	-- lvl 1 - 40%
	-- lvl 2 - 50%
	local procChance = f32(f32((level + 1) / (level + 4)) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local Buff = J.Buff
		local Dungeon = J.Dungeon
		for _, ch in J.Actor.chars() do
			if ch == attacker or ch == defender or ch.alignment == attacker.alignment then
				continue
			end
			if ch.fieldOfView ~= nil and (ch.fieldOfView[attacker.pos] or ch.fieldOfView[defender.pos]) then
				if ch == Dungeon.hero then
					Buff.affect(defender, J.Vertigo, 5)
				else
					Buff.affect(ch, J.Terror, f32(powerMulti * 5)).object = attacker:id()
				end
			end
		end

		Class.make(J.Flare, 5, 24):color(0xFF0000, true):show(attacker.sprite, 1)
	end

	return damage
end

function Eldritch:glowing(): any
	if GREY == nil then
		GREY = Class.make(J.ItemSprite.Glowing, 0x222222)
	end
	return GREY
end

return Eldritch
