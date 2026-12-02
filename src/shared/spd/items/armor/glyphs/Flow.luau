-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/glyphs/Flow.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Glyph = J.Armor.Glyph
local Flow = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Flow", Glyph)

local BLUE: any = nil

function Flow:proc(_armor: any, _attacker: any, _defender: any, damage: number): number
	--no proc effect, triggers in Char.speed()
	return damage
end

function Flow.speedBoost(owner: any, level: number): number
	if level == -1 then
		return 1
	end

	local Dungeon = J.Dungeon
	local duration = f32(f32(f32(level + 2) / 4) * Glyph.genericProcChanceMultiplier(owner))
	if Dungeon.level.water[owner.pos] and duration > 0.5 then
		--Each step is half a turn, so an extra step every 2nd upgrade lvl essentially, assuming no other speed boosts
		J.Buff.prolong(owner, Flow.FlowTracker, f32(duration - 0.5))
	end

	if Dungeon.level.water[owner.pos] or owner:buff(Flow.FlowTracker) ~= nil then
		if owner.sprite ~= nil and owner.sprite.visible then
			local particles = 2 + Jm.toInt(J.Random.Float(f32(1 + f32(level / 2))))
			local Speck = J.Speck
			owner.sprite:emitter():startDelayed(Speck.factory(Speck.BLUE_LIGHT), f32(0.02), particles, f32(0.05))
		end
		return 2
	end

	return 1
end

function Flow:glowing(): any
	if BLUE == nil then
		BLUE = Class.make(J.ItemSprite.Glowing, 0x0000FF)
	end
	return BLUE
end

-- ---------- FlowTracker ----------

local FlavourBuff = J.FlavourBuff
local FlowTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.glyphs.Flow$FlowTracker", FlavourBuff)
Flow.FlowTracker = FlowTracker

return Flow
