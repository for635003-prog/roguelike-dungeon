-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/spells/Spell.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The base of the spells, ported with VaultBeacon (items/quest), which extends it.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Spell = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.spells.Spell", Item)

Spell.AC_CAST = "CAST"

function Spell:init()
	Item.init(self)
	--affects how strongly on-scroll talents trigger from this scroll
	self.talentFactor = 1
	--the chance (0-1) of whether on-scroll talents trigger from this potion
	self.talentChance = 1

	self.stackable = true
	self._defaultAction = Spell.AC_CAST
end

function Spell:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Spell.AC_CAST)
	return actions
end

function Spell:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Spell.AC_CAST then
		if Item.curUser:buff(J.MagicImmune) ~= nil then
			J.GLog.w(J.Messages.get(self, "no_magic"))
			return
		end

		self:onCast(hero)
	end
end

function Spell:isIdentified(): boolean
	return true
end

function Spell:isUpgradable(): boolean
	return false
end

-- protected abstract void onCast(Hero hero );
function Spell:onCast(_hero: any)
	error("Spell.onCast is abstract")
end

return Spell
