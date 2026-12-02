-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Affection.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static Glowing is made the first time it is asked for.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Affection = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Affection", Glyph)

local PINK: any = nil

function Affection:proc(armor: any, attacker: any, defender: any, damage: number): number
	local level = math.max(0, armor:buffedLvl())

	-- lvl 0 - 20%
	-- lvl 1 ~ 27%
	-- lvl 2 ~ 33%
	local procChance = f32(f32(f32(level + 2) / f32(level + 10)) * self:procChanceMultiplier(defender))
	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		local Charm = J.Charm
		J.Buff.affect(attacker, Charm, Jm.round(f32(Charm.DURATION * powerMulti))).object = defender:id()
		local Speck = J.Speck
		attacker.sprite:centerEmitter():start(Speck.factory(Speck.HEART), f32(0.2), 5)
	end

	return damage
end

function Affection:glowing(): any
	if PINK == nil then
		PINK = Class.make(J.ItemSprite.Glowing, 0xFF4488)
	end
	return PINK
end

return Affection
