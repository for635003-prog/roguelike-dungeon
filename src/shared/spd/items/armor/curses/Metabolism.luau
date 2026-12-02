-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/curses/Metabolism.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Metabolism = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.curses.Metabolism", Glyph)

local BLACK: any = nil

function Metabolism:proc(_armor: any, _attacker: any, defender: any, damage: number): number
	local procChance = f32(f32(1 / f32(6)) * self:procChanceMultiplier(defender))
	if J.Random.Float() < procChance and Class.isA(defender, J.Hero) then
		local Hunger = J.Hunger
		--assumes using up 10% of starving, and healing of 1 hp per 10 turns;
		local healing = math.min(Jm.toInt(Hunger.STARVING) // 100, defender.HT - defender.HP)

		if healing > 0 then
			local hunger = J.Buff.affect(defender, Hunger)

			if not hunger:isStarving() then
				hunger:affectHunger(healing * -10)

				defender.HP += healing
				defender.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(healing), J.FloatingText.HEALING)
			end
		end
	end

	return damage
end

function Metabolism:glowing(): any
	if BLACK == nil then
		BLACK = Class.make(J.ItemSprite.Glowing, 0x000000)
	end
	return BLACK
end

function Metabolism:curse(): boolean
	return true
end

return Metabolism
