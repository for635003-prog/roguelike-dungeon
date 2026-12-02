-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/DwarfToken.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Imp.Quest is called directly: the Imp is ported (#110).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local DwarfToken = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.DwarfToken", Item)

local function quest(): any
	return J.Imp.Quest
end

function DwarfToken:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.TOKEN or 0

	self.stackable = true
	self.unique = true
end

function DwarfToken:isUpgradable(): boolean
	return false
end

function DwarfToken:isIdentified(): boolean
	return true
end

function DwarfToken:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if quest().mirrorUsed then
		J.GLog.i(J.Messages.get(self, "discard"))
		hero:next()
		return true
	end
	return Item.doPickUp(self, hero, pos)
end

function DwarfToken:desc(): string
	local Quest = quest()
	if Quest.isOld() then
		return J.Messages.get(self, "desc_old")
	else
		return Item.desc(self)
	end
end

return DwarfToken
