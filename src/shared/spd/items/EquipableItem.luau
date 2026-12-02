-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/EquipableItem.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- doUnequip(hero, collect) is doUnequip(hero, collect, true): one method, a nil `single` is true.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local EquipableItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.EquipableItem", Item)

EquipableItem.AC_EQUIP = "EQUIP"
EquipableItem.AC_UNEQUIP = "UNEQUIP"

function EquipableItem:init()
	Item.init(self)
	self.bones = true
end

function EquipableItem:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(if self:isEquipped(hero) then EquipableItem.AC_UNEQUIP else EquipableItem.AC_EQUIP)
	return actions
end

function EquipableItem:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	if Item.doPickUp(self, hero, pos) then
		local Document = J.Document
		if not self:isIdentified() and not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_IDING) then
			J.GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_IDING)
		end
		return true
	else
		return false
	end
end

EquipableItem.slotOfUnequipped = -1

function EquipableItem:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == EquipableItem.AC_EQUIP then
		--In addition to equipping itself, item reassigns itself to the quickslot
		--This is a special case as the item is being removed from inventory, but is staying with the hero.
		local quickslot = J.Dungeon.quickslot
		local slot = quickslot:getSlot(self)
		EquipableItem.slotOfUnequipped = -1
		self:doEquip(hero)
		if slot ~= -1 then
			quickslot:setSlot(slot, self)
			Item.updateQuickslot()
		--if this item wasn't quickslotted, but the item it is replacing as equipped was
		--then also have the item occupy the unequipped item's quickslot
		elseif EquipableItem.slotOfUnequipped ~= -1 and self:defaultAction() ~= nil then
			quickslot:setSlot(EquipableItem.slotOfUnequipped, self)
			Item.updateQuickslot()
		end
	elseif action == EquipableItem.AC_UNEQUIP then
		self:doUnequip(hero, true)
	end
end

function EquipableItem:doDrop(hero: any)
	if not self:isEquipped(hero) or self:doUnequip(hero, false, false) then
		Item.doDrop(self, hero)
	end
end

function EquipableItem:cast(user: any, dst: number)
	if self:isEquipped(user) then
		if self._quantity == 1 and not self:doUnequip(user, false, false) then
			return
		end
	end

	Item.cast(self, user, dst)
end

function EquipableItem.equipCursed(hero: any)
	hero.sprite:emitter():burst(J.ShadowParticle.CURSE, 6)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
end

function EquipableItem:timeToEquip(_hero: any): number
	return 1
end

-- public abstract boolean doEquip( Hero hero );
function EquipableItem:doEquip(_hero: any): boolean
	error("abstract method EquipableItem.doEquip called on " .. tostring(Class.of(self)), 2)
end

function EquipableItem:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if single == nil then
		single = true
	end

	if
		self.cursed
		and hero:buff(J.MagicImmune) == nil
		and (not hero.belongings:lostInventory() or self:keptThroughLostInventory())
	then
		J.GLog.w(J.Messages.get(EquipableItem, "unequip_cursed"))
		return false
	end

	if single then
		hero:spendAndNext(self:timeToEquip(hero))
	else
		hero:spend(self:timeToEquip(hero))
	end

	local quickslot = J.Dungeon.quickslot
	EquipableItem.slotOfUnequipped = quickslot:getSlot(self)

	--temporarily keep this item so it can be collected
	local wasKept = self.keptThoughLostInvent
	self.keptThoughLostInvent = true
	if not collect or not self:collect(hero.belongings.backpack) then
		self:onDetach()
		quickslot:clearItem(self)
		Item.updateQuickslot()
		if collect then
			J.Dungeon.level:drop(self, hero.pos).sprite:drop()
		end
	end
	self.keptThoughLostInvent = wasKept

	return true
end

function EquipableItem:activate(_ch: any) end

return EquipableItem
