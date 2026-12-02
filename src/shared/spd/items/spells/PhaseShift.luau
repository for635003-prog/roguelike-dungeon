-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/PhaseShift.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local TargetedSpell = J.TargetedSpell
local PhaseShift = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.PhaseShift", TargetedSpell)

local OUT_QUANTITY = 6

function PhaseShift:init()
	TargetedSpell.init(self)
	self._image = J.ItemSpriteSheet.PHASE_SHIFT
	self.usesTargeting = true
	self.talentChance = f32(1 / OUT_QUANTITY)
end

function PhaseShift:affectTarget(bolt: any, _hero: any)
	local ch = J.Actor.findChar(bolt.collisionPos)
	local Char = J.Char

	if ch ~= nil then
		if J.ScrollOfTeleportation.teleportChar(ch) then
			if Class.isA(ch, J.Mob) then
				if ch.state == ch.HUNTING then
					ch.state = ch.WANDERING
				end
				ch:beckon(J.Dungeon.level:randomDestination(ch))
			end
			if not Char.hasProp(ch, Char.Property.BOSS) and not Char.hasProp(ch, Char.Property.MINIBOSS) then
				J.Buff.affect(ch, J.Paralysis, J.Paralysis.DURATION)
			end
		end
	else
		J.GLog.w(J.Messages.get(self, "no_target"))
	end

	self:onSpellused()
end

function PhaseShift:value(): number
	return Jm.toInt(f32(60 * f32(self._quantity / OUT_QUANTITY)))
end

function PhaseShift:energyVal(): number
	return Jm.toInt(f32(12 * f32(self._quantity / OUT_QUANTITY)))
end

-- ---------- PhaseShift.Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.PhaseShift$Recipe", SimpleRecipe)
PhaseShift.Recipe = Recipe
Recipe.OUT_QUANTITY = OUT_QUANTITY

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.ScrollOfTeleportation)
	self.inQuantity = J.JArray.of(1)

	self._cost = 10

	self.output = PhaseShift
	self.outQuantity = OUT_QUANTITY
end

return PhaseShift
