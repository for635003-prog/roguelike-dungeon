-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Dazzling.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Enchantment = J.Weapon.Enchantment
local Dazzling = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Dazzling", Enchantment)

local BLACK: any = nil

function Dazzling:proc(_weapon: any, attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / 10) * self:procChanceMultiplier(attacker))
	if J.Random.Float() < procChance then
		local Dungeon = J.Dungeon
		local Blindness = J.Blindness
		for _, ch in J.Actor.chars() do
			if ch.fieldOfView ~= nil and ch.fieldOfView[defender.pos] then
				J.Buff.prolong(
					ch,
					Blindness,
					if ch == attacker then Blindness.DURATION else f32(Blindness.DURATION / 2)
				)
				if ch == Dungeon.hero then
					J.GameScene.flash(Jm.i32(0x80FFFFFF))
				end
			end
		end
		if Dungeon.level.heroFOV[attacker.pos] or Dungeon.level.heroFOV[defender.pos] then
			J.Sample.INSTANCE:play(J.Assets.Sounds.BLAST)
		end
	end

	return damage
end

function Dazzling:curse(): boolean
	return true
end

function Dazzling:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Dazzling
