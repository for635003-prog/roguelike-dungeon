-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Swiftness.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Swiftness = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Swiftness", Glyph)

local YELLOW: any = nil

function Swiftness:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggers in Char.speed()
	return damage
end

function Swiftness.speedBoost(owner: any, level: number): number
	if level == -1 then
		return 1
	end

	local enemyNear = false
	--an enemy counts as 'near' if they are within a 3-tile passable path of the hero
	--yes this does mean that things like visible trap tiles and chasms count as walls
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(owner.pos, J.Dungeon.level.passable, 3)
	for _, ch in J.Actor.chars() do
		if ch.alignment == J.Char.Alignment.ENEMY and PathFinder.distance[ch.pos] ~= Jm.INT_MAX then
			enemyNear = true
		end
	end
	if enemyNear then
		return 1
	else
		if owner.sprite ~= nil and owner.sprite.visible then
			local particles = 1 + Jm.toInt(J.Random.Float(f32(1 + f32(level / f32(5)))))
			local Speck = J.Speck
			owner.sprite:emitter():startDelayed(Speck.factory(Speck.YELLOW_LIGHT), f32(0.02), particles, f32(0.05))
		end
		return f32(f32(f32(1.2) + f32(f32(0.04) * level)) * Glyph.genericProcChanceMultiplier(owner))
	end
end

function Swiftness:glowing(): any
	if YELLOW == nil then
		YELLOW = Class.make(J.ItemSprite.Glowing, 0xFFFF00)
	end
	return YELLOW
end

return Swiftness
