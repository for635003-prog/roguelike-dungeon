-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/Runestone.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Runestone = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.Runestone", Item)

function Runestone:init()
	Item.init(self)
	self.stackable = true
	self._defaultAction = Item.AC_THROW

	--anonymous stones don't count as consumed, do not drop, etc.
	--useful for stones which are only spawned for their effects
	self.anonymous = false
end

function Runestone:anonymize()
	self._image = J.ItemSpriteSheet.STONE_HOLDER or 0
	self.anonymous = true
end

function Runestone:onThrow(cell: number)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	--/inventory stones are thrown like normal items, other stones don't trigger when thrown into pits
	if
		Class.isA(self, J.InventoryStone)
		or Dungeon.hero:buff(J.MagicImmune) ~= nil
		or (Dungeon.level.pit[cell] and Actor.findChar(cell) == nil)
	then
		if not self.anonymous then
			Item.onThrow(self, cell)
		end
	else
		if not self.anonymous then
			J.Catalog.countUse(Class.of(self))
			local Talent = J.Talent
			Talent.onRunestoneUsed(Item.curUser, cell, Class.of(self))
		end
		self:activate(cell)
		if Actor.findChar(cell) == nil then
			Dungeon.level:pressCell(cell)
		end
		local Invisibility = J.Invisibility
		Invisibility.dispel()
	end
end

-- protected abstract void activate(int cell);
function Runestone:activate(_cell: number)
	error("abstract method Runestone.activate called on " .. tostring(Class.of(self)), 2)
end

function Runestone:isUpgradable(): boolean
	return false
end

function Runestone:isIdentified(): boolean
	return true
end

function Runestone:value(): number
	return 15 * self._quantity
end

function Runestone:energyVal(): number
	return 3 * self._quantity
end

-- ---------- PlaceHolder ----------

local PlaceHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.Runestone$PlaceHolder", Runestone)
Runestone.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_HOLDER or 0
end

function PlaceHolder:activate(_cell: number)
	--does nothing
end

function PlaceHolder:isSimilar(item: any): boolean
	return Class.isA(item, Runestone)
end

function PlaceHolder:info(): string
	return ""
end

return Runestone
