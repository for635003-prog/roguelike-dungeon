-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/curses/Annoying.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made on first use, by the view that asks for it (ItemSprite).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Enchantment = J.Weapon.Enchantment
local Annoying = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.curses.Annoying", Enchantment)

local BLACK: any = nil

function Annoying:proc(_weapon: any, attacker: any, _defender: any, damage: number): number
	local Random = J.Random
	local procChance = f32(f32(1 / 20) * self:procChanceMultiplier(attacker))
	if Random.Float() < procChance then
		for _, mob in J.Dungeon.level.mobs:toArray() do
			mob:beckon(attacker.pos)
		end
		local Speck = J.Speck
		attacker.sprite:centerEmitter():start(Speck.factory(Speck.SCREAM), f32(0.3), 3)
		J.Sample.INSTANCE:play(J.Assets.Sounds.MIMIC)
		J.Invisibility.dispel()
		local GLog = J.GLog
		local Messages = J.Messages
		--~1/100 for each rare line, ~1/10 for each common line
		if Random.Int(33) ~= 0 then
			GLog.n(Messages.get(self, "msg_" .. string.format("%d", Random.IntRange(1, 10))))
		else
			GLog.n(Messages.get(self, "msg_" .. string.format("%d", Random.IntRange(11, 13))))
		end
	end

	return damage
end

function Annoying:curse(): boolean
	return true
end

function Annoying:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

return Annoying
