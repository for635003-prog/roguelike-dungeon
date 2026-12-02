-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/spells/TargetedClericSpell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- An abstract class: onTargetSelected(tome, hero, target) is given by each spell; `target` is a
-- Java Integer, so it may be nil. The anonymous CellSelector.Listener of onCast is an instance of
-- CellSelector.Listener with onSelect and prompt on it (as ArmorAbility's).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ClericSpell = J.ClericSpell
local TargetedClericSpell =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.spells.TargetedClericSpell", ClericSpell)

function TargetedClericSpell:onCast(tome: any, hero: any)
	local listener = Class.make(J.CellSelector.Listener)
	listener.onSelect = function(_: any, cell: number?)
		self:onTargetSelected(tome, hero, cell)
	end
	listener.prompt = function(_: any): string?
		return self:targetingPrompt()
	end
	J.GameScene.selectCell(listener)
end

function TargetedClericSpell:targetingFlags(): number
	return J.Ballistica.MAGIC_BOLT
end

function TargetedClericSpell:targetingPrompt(): string
	return J.Messages.get(self, "prompt")
end

function TargetedClericSpell:onTargetSelected(_tome: any, _hero: any, _target: number?)
	error("TargetedClericSpell.onTargetSelected is abstract", 2)
end

return TargetedClericSpell
