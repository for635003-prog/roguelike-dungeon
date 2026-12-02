-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/LostBackpack.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local LostBackpack = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.LostBackpack", Item)

function LostBackpack:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.BACKPACK or 0

	self.unique = true
end

function LostBackpack:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	local LostInventory = J.LostInventory
	if hero:buff(LostInventory) ~= nil then
		hero:buff(LostInventory):detach()
	end

	local Talent = J.Talent
	local MagicalHolster = J.MagicalHolster
	local holster = hero.belongings:getItem(MagicalHolster)
	-- selene: allow(if_same_then_else)
	for _, i in hero.belongings do
		if i:keptThroughLostInventory() then
			i.keptThoughLostInvent = false --don't reactivate, was previously activated
		else
			if Class.isA(i, J.EquipableItem) and i:isEquipped(hero) then
				i:activate(hero)
			elseif Class.isA(i, J.CloakOfShadows) and hero:hasTalent(Talent.LIGHT_CLOAK) then
				i:activate(hero)
			elseif Class.isA(i, J.HolyTome) and hero:hasTalent(Talent.LIGHT_READING) then
				i:activate(hero)
			elseif Class.isA(i, J.Wand) then
				if holster ~= nil and holster:contains(i) then
					i:charge(hero, MagicalHolster.HOLSTER_SCALE_FACTOR)
				else
					i:charge(hero)
				end
			elseif Class.isA(i, J.MagesStaff) then
				i:applyWandChargeBuff(hero)
			end
		end
	end

	hero:updateHT(false)

	Item.updateQuickslot()
	J.Sample.INSTANCE:play(J.Assets.Sounds.DEWDROP)
	hero:spendAndNext(self:pickupDelay())
	J.GameScene.pickUp(self, pos)
	hero.sprite:updateArmor()

	J.Notes.remove(J.Notes.Landmark.LOST_PACK)
	return true
end

return LostBackpack
