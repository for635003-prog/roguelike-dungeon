-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/ScrollOfIdentify.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local InventoryScroll = J.InventoryScroll
local ScrollOfIdentify =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.ScrollOfIdentify", InventoryScroll)

function ScrollOfIdentify:init()
	InventoryScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_IDENTIFY

	self.bones = true
end

function ScrollOfIdentify:usableOnItem(item: any): boolean
	return not item:isIdentified()
end

function ScrollOfIdentify:onItemSelected(item: any)
	local curUser = J.Item.curUser
	curUser.sprite.parent:add(Class.make(J.Identification, curUser.sprite:center():offset(0, -16)))

	ScrollOfIdentify.IDItem(item)
end

function ScrollOfIdentify.IDItem(item: any)
	local GLog = J.GLog
	local Messages = J.Messages
	if J.ShardOfOblivion.passiveIDDisabled() then
		local ShardOfOblivion = J.ShardOfOblivion
		-- the original's four branches, one per item kind
		-- selene: allow(if_same_then_else)
		if Class.isA(item, J.Weapon) then
			item:setIDReady()
			GLog.p(Messages.get(ShardOfOblivion, "identify_ready"), item:name())
			return
		elseif Class.isA(item, J.Armor) then
			item:setIDReady()
			GLog.p(Messages.get(ShardOfOblivion, "identify_ready"), item:name())
			return
		elseif Class.isA(item, J.Ring) then
			item:setIDReady()
			GLog.p(Messages.get(ShardOfOblivion, "identify_ready"), item:name())
			return
		elseif Class.isA(item, J.Wand) then
			item:setIDReady()
			GLog.p(Messages.get(ShardOfOblivion, "identify_ready"), item:name())
			return
		end
	end

	item:identify()
	GLog.i(Messages.get(ScrollOfIdentify, "it_is", item:title()))
	J.Badges.validateItemLevelAquired(item)
end

function ScrollOfIdentify:value(): number
	return if self:isKnown() then 30 * self._quantity else InventoryScroll.value(self)
end

return ScrollOfIdentify
