-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/journal/DocumentPage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `page` shares its name with the methods page()/page(String), which are one method (no
-- argument reads, one sets), so the field is `_page` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local DocumentPage = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.journal.DocumentPage", Item)

function DocumentPage:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.MASTERY or 0

	self._page = nil
end

-- public abstract Document document();
function DocumentPage:document(): any
	error("abstract method DocumentPage.document called on " .. tostring(Class.of(self)), 2)
end

-- page() reads, page(page) sets
function DocumentPage:page(page: string?): string?
	if page ~= nil then
		self._page = page
		return nil
	end
	return self._page
end

function DocumentPage:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		return self:doPickUp(hero, hero.pos)
	end
	local GameScene = J.GameScene
	local Document = J.Document
	GameScene.pickUpJournal(self, pos)
	GameScene.flashForDocument(self:document(), self:page())
	local WndJournal = J.WndJournal
	if self:document() == Document.ADVENTURERS_GUIDE then
		WndJournal.last_index = 1
	elseif self:document() == Document.ALCHEMY_GUIDE then
		WndJournal.last_index = 2
		WndJournal.AlchemyTab.currentPageIdx = self:document():pageIdx(self:page())
	elseif self:document():isLoreDoc() then
		WndJournal.last_index = 3
		WndJournal.CatalogTab.currentItemIdx = 3
	end
	self:document():findPage(self._page)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ITEM)
	hero:spendAndNext(self:pickupDelay())
	return true
end

function DocumentPage:isUpgradable(): boolean
	return false
end

function DocumentPage:isIdentified(): boolean
	return true
end

local PAGE = "page"

function DocumentPage:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(PAGE, self:page())
end

function DocumentPage:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self._page = bundle:getString(PAGE)
end

return DocumentPage
