-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Entanglement.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Entanglement = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Entanglement", Glyph)

local BROWN: any = nil

function Entanglement:proc(armor: any, _attacker: any, defender: any, damage: number): number
	local level = math.max(0, armor:buffedLvl())
	local procChance = f32(f32(1 / f32(4)) * self:procChanceMultiplier(defender))

	if J.Random.Float() < procChance then
		local powerMulti = math.max(1, procChance)

		J.Buff.affect(defender, J.Earthroot.Armor):level(Jm.round(f32((5 + 2 * level) * powerMulti)))
		J.CellEmitter.bottom(defender.pos):start(J.EarthParticle.FACTORY, f32(0.05), 8)
		if defender == J.Dungeon.hero then
			J.PixelScene.shake(1, f32(0.4))
		end
	end

	return damage
end

function Entanglement:glowing(): any
	if BROWN == nil then
		BROWN = Class.make(J.ItemSprite.Glowing, 0x663300)
	end
	return BROWN
end

return Entanglement
