-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/KindofMisc.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local EquipableItem = J.EquipableItem
local KindofMisc = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.KindofMisc", EquipableItem)

function KindofMisc:doEquip(hero: any): boolean
	local Artifact = J.Artifact
	local Ring = J.Ring

	local equipFull = false
	if Class.isA(self, Artifact) and hero.belongings._artifact ~= nil and hero.belongings._misc ~= nil then
		--see if we can re-arrange items first
		if Class.isA(hero.belongings._misc, Ring) and hero.belongings._ring == nil then
			hero.belongings._ring = hero.belongings._misc
			hero.belongings._misc = nil
		else
			equipFull = true
		end
	elseif Class.isA(self, Ring) and hero.belongings._misc ~= nil and hero.belongings._ring ~= nil then
		--see if we can re-arrange items first
		if Class.isA(hero.belongings._misc, Artifact) and hero.belongings._artifact == nil then
			hero.belongings._artifact = hero.belongings._misc
			hero.belongings._misc = nil
		else
			equipFull = true
		end
	end

	if equipFull then
		local miscs = J.JArray.new(3)
		miscs[0] = hero.belongings._artifact
		miscs[1] = hero.belongings._misc
		miscs[2] = hero.belongings._ring

		local enabled = J.JArray.new(3, false)
		enabled[0] = miscs[0] ~= nil
		enabled[1] = miscs[1] ~= nil
		enabled[2] = miscs[2] ~= nil

		--force swapping with the same type of item if 2x of that type is already present
		if Class.isA(self, Ring) and Class.isA(hero.belongings._misc, Ring) then
			enabled[0] = false --disable artifact
		elseif Class.isA(self, Artifact) and Class.isA(hero.belongings._misc, Artifact) then
			enabled[2] = false --disable ring
		end

		local Messages = J.Messages
		local WndOptions = J.WndOptions
		-- the original's anonymous subclass overrides enabled, which the constructor calls
		local wnd = Class.makeWith(
			WndOptions,
			{
				enabled = function(_this: any, index: number): boolean
					return enabled[index]
				end,
			},
			Class.make(J.ItemSprite, self),
			Messages.get(KindofMisc, "unequip_title"),
			Messages.get(KindofMisc, "unequip_message"),
			if miscs[0] == nil then "---" else Messages.titleCase(miscs[0]:title()),
			if miscs[1] == nil then "---" else Messages.titleCase(miscs[1]:title()),
			if miscs[2] == nil then "---" else Messages.titleCase(miscs[2]:title())
		)
		wnd.onSelect = function(_this: any, index: number)
			local Dungeon = J.Dungeon
			local equipped = miscs[index]
			--we directly remove the item because we want to have inventory capacity
			-- to unequip the equipped one, but don't want to trigger any other
			-- item detaching logic
			local slot = Dungeon.quickslot:getSlot(self)
			EquipableItem.slotOfUnequipped = -1
			Dungeon.hero.belongings.backpack.items:remove(self)
			if equipped:doUnequip(hero, true, false) then
				--swap out equip in misc slot if needed
				if index == 0 and Class.isA(self, Ring) then
					hero.belongings._artifact = hero.belongings._misc
					hero.belongings._misc = nil
				elseif index == 2 and Class.isA(self, Artifact) then
					hero.belongings._ring = hero.belongings._misc
					hero.belongings._misc = nil
				end
				Dungeon.hero.belongings.backpack.items:add(self)
				self:doEquip(hero)
			else
				Dungeon.hero.belongings.backpack.items:add(self)
			end
			if slot ~= -1 then
				Dungeon.quickslot:setSlot(slot, self)
			elseif EquipableItem.slotOfUnequipped ~= -1 and self:defaultAction() ~= nil then
				Dungeon.quickslot:setSlot(EquipableItem.slotOfUnequipped, self)
			end
			J.Item.updateQuickslot()
		end
		J.GameScene.show(wnd)

		return false
	else
		-- 15/25% chance
		local Talent = J.Talent
		if
			hero.heroClass ~= J.HeroClass.CLERIC
			and hero:hasTalent(Talent.HOLY_INTUITION)
			and self.cursed
			and not self.cursedKnown
			and J.Random.Int(20) < 1 + 2 * hero:pointsInTalent(Talent.HOLY_INTUITION)
		then
			self.cursedKnown = true
			J.GLog.p(J.Messages.get(self, "curse_detected"))
			return false
		end

		if Class.isA(self, Artifact) then
			if hero.belongings._artifact == nil then
				hero.belongings._artifact = self
			else
				hero.belongings._misc = self
			end
		elseif Class.isA(self, Ring) then
			if hero.belongings._ring == nil then
				hero.belongings._ring = self
			else
				hero.belongings._misc = self
			end
		end

		self:detach(hero.belongings.backpack)

		Talent.onItemEquipped(hero, self)
		self:activate(hero)

		self.cursedKnown = true
		if self.cursed then
			EquipableItem.equipCursed(hero)
			J.GLog.n(J.Messages.get(self, "equip_cursed", self))
		end

		hero:spendAndNext(self:timeToEquip(hero))
		return true
	end
end

function KindofMisc:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if EquipableItem.doUnequip(self, hero, collect, single) then
		if hero.belongings._artifact == self then
			hero.belongings._artifact = nil
		elseif hero.belongings._misc == self then
			hero.belongings._misc = nil
		elseif hero.belongings._ring == self then
			hero.belongings._ring = nil
		end

		return true
	else
		return false
	end
end

function KindofMisc:isEquipped(hero: any): boolean
	return hero ~= nil
		and (hero.belongings:artifact() == self or hero.belongings:misc() == self or hero.belongings:ring() == self)
end

return KindofMisc
