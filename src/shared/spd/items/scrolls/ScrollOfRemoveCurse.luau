-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfRemoveCurse.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryScroll = J.InventoryScroll
local ScrollOfRemoveCurse =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfRemoveCurse", InventoryScroll)

function ScrollOfRemoveCurse:init()
	InventoryScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_REMCURSE
	self.preferredBag = J.Belongings.Backpack
end

function ScrollOfRemoveCurse:doRead()
	local curUser = J.Item.curUser
	local Actor = J.Actor
	local TormentedSpirit = J.TormentedSpirit

	local spirit = nil
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if Class.isA(Actor.findChar(curUser.pos + i), TormentedSpirit) then
			spirit = Actor.findChar(curUser.pos + i)
		end
	end
	if spirit ~= nil then
		self:identify()
		J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
		self:readAnimation()

		Class.make(J.Flare, 6, 32):show(curUser.sprite, 2)

		local Degrade = J.Degrade
		if curUser:buff(Degrade) ~= nil then
			J.Buff.detach(curUser, Degrade)
		end

		self:detach(curUser.belongings.backpack)
		J.GLog.p(J.Messages.get(self, "spirit"))
		spirit:cleanse()
	else
		InventoryScroll.doRead(self)
	end
end

function ScrollOfRemoveCurse:usableOnItem(item: any): boolean
	return ScrollOfRemoveCurse.uncursable(item)
end

function ScrollOfRemoveCurse.uncursable(item: any): boolean
	local hero = J.Dungeon.hero
	if item:isEquipped(hero) and hero:buff(J.Degrade) ~= nil then
		return true
	end
	if
		(Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand))
		and ((not item:isIdentified() and not item.cursedKnown) or item.cursed)
	then
		return true
	elseif Class.isA(item, J.Weapon) then
		return item:hasCurseEnchant()
	elseif Class.isA(item, J.Armor) then
		return item:hasCurseGlyph()
	else
		return false
	end
end

function ScrollOfRemoveCurse:onItemSelected(item: any)
	local curUser = J.Item.curUser
	Class.make(J.Flare, 6, 32):show(curUser.sprite, 2)

	local procced = ScrollOfRemoveCurse.uncurse(curUser, item)

	local Degrade = J.Degrade
	if curUser:buff(Degrade) ~= nil then
		J.Buff.detach(curUser, Degrade)
		procced = true
	end

	if procced then
		J.GLog.p(J.Messages.get(self, "cleansed"))
	else
		J.GLog.i(J.Messages.get(self, "not_cleansed"))
	end
end

-- uncurse(hero, items...)
function ScrollOfRemoveCurse.uncurse(hero: any, ...: any): boolean
	local Wand = J.Wand
	local procced = false
	for k = 1, select("#", ...) do
		local item = select(k, ...)
		if item ~= nil then
			item.cursedKnown = true
			if item.cursed then
				procced = true
				item.cursed = false
			end
		end
		if Class.isA(item, J.Weapon) then
			local w = item
			if w:hasCurseEnchant() then
				w:enchant(nil)
				procced = true
			end
		end
		if Class.isA(item, J.Armor) then
			local a = item
			if a:hasCurseGlyph() then
				a:inscribe(nil)
				procced = true
			end
		end
		if Class.isA(item, Wand) then
			item:updateLevel()
		end
	end

	if procced then
		if hero ~= nil then
			hero.sprite:emitter():start(J.ShadowParticle.UP, J.Jm.f32(0.05), 10)
			hero:updateHT(false) --for ring of might
			J.Item.updateQuickslot()
		end

		J.Badges.validateClericUnlock()
	end

	return procced
end

function ScrollOfRemoveCurse:value(): number
	return if self:isKnown() then 30 * self._quantity else InventoryScroll.value(self)
end

return ScrollOfRemoveCurse
