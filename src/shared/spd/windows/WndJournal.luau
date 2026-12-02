-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndJournal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static nested tabs are fields of this module: GuideTab, AlchemyTab, NotesTab, CatalogTab
-- and BadgesTab. The anonymous IconTabs, ListItems, RedButtons, GridItems and the CatalogTab's
-- ScrollingGridPane are objects of their classes with their overrides assigned (docs/PORTING.md
-- section 3). The private static INSTANCE is `WndJournal.INSTANCE`; the private static helpers
-- addGridItems, addGridEntities and addGridDocuments are local functions. Component's
-- `width`/`height` fields are `_width`/`_height`, a Window's keep their names; ScrollPane's
-- `content` is `_content`, IconTitle's `icon` method keeps its name. Layout arithmetic that Java
-- does in floats is in Jm.f32.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndTabbed = J.WndTabbed
local Component = J.Component
local WndJournal = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndJournal", WndTabbed)
-- public WndJournal(): PixelScene.restoreWindows can make it again
WndJournal.__publicNoArgInit = true

local P = "com.shatteredpixel.shatteredpixeldungeon.windows.WndJournal$"

WndJournal.WIDTH_P = 126
WndJournal.HEIGHT_P = 180

WndJournal.WIDTH_L = 216
WndJournal.HEIGHT_L = 130

local ITEM_HEIGHT = 18

WndJournal.last_index = 0

WndJournal.INSTANCE = nil :: any

local GuideTab = Class.new(P .. "GuideTab", Component)
WndJournal.GuideTab = GuideTab
local AlchemyTab = Class.new(P .. "AlchemyTab", Component)
WndJournal.AlchemyTab = AlchemyTab
local NotesTab = Class.new(P .. "NotesTab", Component)
WndJournal.NotesTab = NotesTab
local CatalogTab = Class.new(P .. "CatalogTab", Component)
WndJournal.CatalogTab = CatalogTab
local BadgesTab = Class.new(P .. "BadgesTab", Component)
WndJournal.BadgesTab = BadgesTab

local function playClick(...: any)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, ...)
end

-- an IconTab of the window whose select shows its tab and sets last_index
local function iconTab(wnd: any, icon: any, tabField: string, index: number): any
	local tab = Class.make(WndTabbed.IconTab, wnd, icon)
	tab.select = function(t: any, value: boolean)
		WndTabbed.IconTab.select(t, value)
		local content = wnd[tabField]
		content.visible = value
		content.active = value
		if value then
			WndJournal.last_index = index
		end
	end
	tab.hoverText = function(_t: any): string?
		return J.Messages.get(wnd[tabField], "title")
	end
	return tab
end

function WndJournal:init()
	WndTabbed.init(self)

	if WndJournal.INSTANCE ~= nil then
		WndJournal.INSTANCE:hide()
	end

	local PixelScene, Icons = J.PixelScene, J.Icons

	local width = if PixelScene.landscape() then WndJournal.WIDTH_L else WndJournal.WIDTH_P
	local height = if PixelScene.landscape() then WndJournal.HEIGHT_L else WndJournal.HEIGHT_P

	self:resize(width, height)

	self.guideTab = Class.make(GuideTab)
	self:add(self.guideTab)
	self.guideTab:setRect(0, 0, width, height)
	self.guideTab:updateList()

	self.alchemyTab = Class.make(AlchemyTab)
	self:add(self.alchemyTab)
	self.alchemyTab:setRect(0, 0, width, height)

	self.notesTab = Class.make(NotesTab)
	self:add(self.notesTab)
	self.notesTab:setRect(0, 0, width, height)
	self.notesTab:updateList()

	self.catalogTab = Class.make(CatalogTab)
	self:add(self.catalogTab)
	self.catalogTab:setRect(0, 0, width, height)
	self.catalogTab:updateList()

	self.badgesTab = Class.make(BadgesTab)
	self:add(self.badgesTab)
	self.badgesTab:setRect(0, 0, width, height)
	self.badgesTab:updateList()

	local tabs = {
		iconTab(self, Icons.JOURNAL:get(), "notesTab", 0),
		iconTab(self, Class.make(J.ItemSprite, J.ItemSpriteSheet.MASTERY, nil), "guideTab", 1),
		iconTab(self, Icons.ALCHEMY:get(), "alchemyTab", 2),
		iconTab(self, Icons.CATALOG:get(), "catalogTab", 3),
		iconTab(self, Icons.BADGES:get(), "badgesTab", 4),
	}

	for _, tab in tabs do
		self:add(tab)
	end

	self:layoutTabs()

	self:select(WndJournal.last_index)

	WndJournal.INSTANCE = self
end

function WndJournal:onSignal(event: any): boolean
	if event.pressed and J.KeyBindings.getActionForKey(event) == J.SPDAction.JOURNAL then
		self:onBackPressed()
		return true
	else
		return WndTabbed.onSignal(self, event)
	end
end

function WndJournal:offset(xOffset: any, yOffset: number?)
	WndTabbed.offset(self, xOffset, yOffset)
	if yOffset == nil then
		return -- offset(Point) calls offset(int, int), which lays the tabs out
	end
	self.guideTab:layout()
	self.alchemyTab:layout()
	self.notesTab:layout()
	self.catalogTab:layout()
end

-- ---------------- GuideTab ----------------

function GuideTab:createChildren()
	self.list = Class.make(J.ScrollingListPane)
	self:add(self.list)
end

function GuideTab:layout()
	Component.layout(self)
	self.list:setRect(self.x, self.y, self._width, self._height)
end

function GuideTab:updateList()
	local Document, Messages, ScrollingListPane = J.Document, J.Messages, J.ScrollingListPane
	local guide = Document.ADVENTURERS_GUIDE
	self.list:addTitle(guide:title())

	for _, page in guide:pageNames() do
		local found = guide:isPageFound(page)
		local item = Class.make(
			ScrollingListPane.ListItem,
			guide:pageSprite(page),
			nil,
			if found
				then Messages.titleCase(guide:pageTitle(page))
				else Messages.titleCase(Messages.get(self, "missing"))
		)
		item.onClick = function(it: any, x: number, y: number): boolean
			if it:inside(x, y) and found then
				playClick()
				J.ShatteredPixelDungeon
					.scene()
					:addToFront(
						Class.make(J.WndStory, guide:pageSprite(page), guide:pageTitle(page), guide:pageBody(page))
					)
				guide:readPage(page)
				return true
			else
				return false
			end
		end
		if not found then
			item:hardlight(0x999999)
			item:hardlightIcon(0x999999)
		end
		self.list:addItem(item)
	end

	self.list:setRect(self.x, self.y, self._width, self._height)
end

-- ---------------- AlchemyTab ----------------

local ALCHEMY_BUTTONS = 9

AlchemyTab.currentPageIdx = 0

local alchemySprites: { string } = {
	"SEED_HOLDER",
	"STONE_HOLDER",
	"FOOD_HOLDER",
	"POTION_HOLDER",
	"SCROLL_HOLDER",
	"BOMB_HOLDER",
	"MISSILE_HOLDER",
	"ELIXIR_HOLDER",
	"SPELL_HOLDER",
}

function AlchemyTab:init()
	Component.init(self)
	self.recipes = Class.make(J.ArrayList)
end

function AlchemyTab:createChildren()
	local RedButton, ItemSprite, ItemSpriteSheet, Document = J.RedButton, J.ItemSprite, J.ItemSpriteSheet, J.Document
	local tab = self
	self.pageButtons = J.JArray.new(ALCHEMY_BUTTONS, nil)
	for i = 0, ALCHEMY_BUTTONS - 1 do
		local idx = i
		local btn = Class.make(RedButton, "")
		btn.onClick = function(_b: any)
			AlchemyTab.currentPageIdx = idx
			tab:updateList()
		end
		self.pageButtons[i] = btn
		if Document.ALCHEMY_GUIDE:isPageFound(i) then
			btn:icon(Class.make(ItemSprite, ItemSpriteSheet[alchemySprites[i + 1]], nil))
		else
			btn:icon(Class.make(ItemSprite, ItemSpriteSheet.SOMETHING, nil))
			btn:enable(false)
		end
		self:add(btn)
	end

	self.title = Class.make(J.IconTitle)
	self.title:icon(Class.make(ItemSprite, ItemSpriteSheet.ALCH_PAGE))
	self.title.visible = false

	self.body = J.PixelScene.renderTextBlock(6)

	self.list = Class.make(J.ScrollPane, Class.make(Component))
	self:add(self.list)
end

function AlchemyTab:layout()
	Component.layout(self)

	local PixelScene = J.PixelScene
	local pageButtons = self.pageButtons
	if self:width() >= 180 then
		local buttonWidth = f32(self:width() / pageButtons.length)
		for i = 0, ALCHEMY_BUTTONS - 1 do
			pageButtons[i]:setRect(f32(self.x + f32(i * buttonWidth)), self.y, buttonWidth, ITEM_HEIGHT)
			PixelScene.align(pageButtons[i])
		end
	else
		--for first row
		local buttonWidth = f32(self:width() / 5)
		local y = 0
		local x = 0
		for i = 0, ALCHEMY_BUTTONS - 1 do
			pageButtons[i]:setRect(f32(self.x + x), f32(self.y + y), buttonWidth, ITEM_HEIGHT)
			PixelScene.align(pageButtons[i])
			x = f32(x + buttonWidth)
			if i == 4 then
				y += ITEM_HEIGHT
				x = 0
				buttonWidth = f32(self:width() / 4)
			end
		end
	end

	local last = pageButtons[ALCHEMY_BUTTONS - 1]
	self.list:setRect(
		self.x,
		f32(last:bottom() + 1),
		self._width,
		f32(f32(f32(self._height - last:bottom()) + self.y) - 1)
	)

	self:updateList()
end

function AlchemyTab:updateList()
	local Document, Window, PixelScene = J.Document, J.Window, J.PixelScene
	local guide = Document.ALCHEMY_GUIDE

	if AlchemyTab.currentPageIdx ~= -1 and not guide:isPageFound(AlchemyTab.currentPageIdx) then
		AlchemyTab.currentPageIdx = -1
	end

	for i = 0, ALCHEMY_BUTTONS - 1 do
		if i == AlchemyTab.currentPageIdx then
			self.pageButtons[i]:icon():color(Window.TITLE_COLOR)
		else
			self.pageButtons[i]:icon():resetColor()
		end
	end

	if AlchemyTab.currentPageIdx == -1 then
		return
	end

	for _, r in self.recipes do
		if r ~= nil then
			r:killAndErase()
			r:destroy()
		end
	end
	self.recipes:clear()

	local content = self.list:content()

	content:clear()

	local title, body = self.title, self.body
	title.visible = true
	title:label(guide:pageTitle(AlchemyTab.currentPageIdx))
	title:setRect(0, 0, self:width(), 10)
	content:add(title)

	body:maxWidth(Jm.toInt(self:width()))
	body:text(guide:pageBody(AlchemyTab.currentPageIdx))
	body:setPos(0, title:bottom())
	content:add(body)

	guide:readPage(AlchemyTab.currentPageIdx)

	local toAdd = J.QuickRecipe.getRecipes(AlchemyTab.currentPageIdx)

	local left
	local top = f32(body:bottom() + 2)
	local w
	local toAddThisRow = Class.make(J.ArrayList)
	while not toAdd:isEmpty() do
		if toAdd:get(0) == nil then
			toAdd:removeAt(0)
			top = f32(top + 6)
		end

		w = 0
		while not toAdd:isEmpty() and toAdd:get(0) ~= nil and w + toAdd:get(0):width() <= self:width() do
			toAddThisRow:add(toAdd:removeAt(0))
			w = Jm.toInt(w + toAddThisRow:get(0):width())
		end

		local spacing = f32((self:width() - w) / (toAddThisRow:size() + 1))
		left = spacing
		while not toAddThisRow:isEmpty() do
			local r = toAddThisRow:removeAt(0)
			r:setPos(left, top)
			left = f32(f32(left + r:width()) + spacing)
			if not toAddThisRow:isEmpty() then
				local spacer = Class.make(J.ColorBlock, 1, 16, 0xFF222222)
				spacer.y = top
				spacer.x = f32(f32(left - f32(spacing / 2)) - 0.5)
				PixelScene.align(spacer)
				content:add(spacer)
			end
			self.recipes:add(r)
			content:add(r)
		end

		if not toAdd:isEmpty() and toAdd:get(0) == nil then
			toAdd:removeAt(0)
		end

		if not toAdd:isEmpty() and toAdd:get(0) ~= nil then
			local spacer = Class.make(J.ColorBlock, self:width(), 1, 0xFF222222)
			spacer.y = f32(top + 16)
			spacer.x = 0
			content:add(spacer)
		end
		top = f32(top + 17)
		toAddThisRow:clear()
	end
	top = f32(top - 1)
	content:setSize(self:width(), top)
	self.list:setSize(self.list:width(), self.list:height())
	self.list:scrollTo(0, 0)
end

-- ---------------- NotesTab ----------------

function NotesTab:createChildren()
	self.grid = Class.make(J.ScrollingGridPane)
	self:add(self.grid)
end

function NotesTab:layout()
	Component.layout(self)
	self.grid:setRect(self.x, self.y, self._width, self._height)
end

function NotesTab:updateList()
	local Messages, Notes, GameScene, ScrollingGridPane = J.Messages, J.Notes, J.GameScene, J.ScrollingGridPane
	local grid = self.grid

	grid:addHeader("_" .. Messages.get(self, "title") .. "_", 9, true)

	grid:addHeader(Messages.get(self, "desc"), 6, true)

	local customRecs = Notes.getRecords(Notes.CustomRecord)

	if not customRecs:isEmpty() then
		grid:addHeader(
			"_"
				.. Messages.get(self, "custom_notes")
				.. "_ ("
				.. customRecs:size()
				.. "/"
				.. Notes.customRecordLimit()
				.. ")"
		)

		for _, rec in customRecs do
			local gridItem = Class.make(ScrollingGridPane.GridItem, rec:icon())
			gridItem.onClick = function(it: any, x: number, y: number): boolean
				if it:inside(x, y) then
					playClick(0.7, 0.7, 1.2)
					GameScene.show(Class.make(J.CustomNoteButton.CustomNoteWindow, rec, WndJournal.INSTANCE))
					return true
				else
					return false
				end
			end

			local secondIcon = rec:secondIcon()
			if secondIcon ~= nil then
				gridItem:addSecondIcon(secondIcon)
			end

			grid:addItem(gridItem)
		end
	end

	local Dungeon = J.Dungeon
	for i = J.Statistics.deepestFloor, 1, -1 do
		local recs = Notes.getRecords(i)

		if i == Dungeon.depth then
			grid:addHeader("_" .. Messages.get(self, "floor_header", i) .. "_")
		else
			grid:addHeader(Messages.get(self, "floor_header", i))
		end
		for _, rec in recs do
			local gridItem = Class.make(ScrollingGridPane.GridItem, rec:icon())
			gridItem.onClick = function(it: any, x: number, y: number): boolean
				if it:inside(x, y) then
					GameScene.show(
						Class.make(J.WndJournalItem, rec:icon(), Messages.titleCase(rec:title()), rec:desc())
					)
					return true
				else
					return false
				end
			end

			local secondIcon = rec:secondIcon()
			if secondIcon ~= nil then
				gridItem:addSecondIcon(secondIcon)
			end

			grid:addItem(gridItem)
		end
	end

	self.custom = Class.make(J.CustomNoteButton)
	grid:content():add(self.custom)
	self.custom:setPos(self._width - self.custom:width() - 1, 0)

	grid:setRect(self.x, self.y, self._width, self._height)
end

-- ---------------- CatalogTab ----------------

local CATALOG_BUTTONS = 4

CatalogTab.currentItemIdx = 0
local scrollPositions = J.JArray.new(CATALOG_BUTTONS, 0)
CatalogTab.scrollPositions = scrollPositions

--sprite locations
local EQUIP_IDX = 0
local CONSUM_IDX = 1
local BESTIARY_IDX = 2
local LORE_IDX = 3

local addGridItems, addGridEntities, addGridDocuments

function CatalogTab:createChildren()
	local RedButton, ItemSprite, ItemSpriteSheet = J.RedButton, J.ItemSprite, J.ItemSpriteSheet
	local tab = self
	self.itemButtons = J.JArray.new(CATALOG_BUTTONS, nil)
	for i = 0, CATALOG_BUTTONS - 1 do
		local idx = i
		local btn = Class.make(RedButton, "")
		btn.onClick = function(_b: any)
			CatalogTab.currentItemIdx = idx
			tab:updateList()
		end
		self.itemButtons[i] = btn
		self:add(btn)
	end
	self.itemButtons[EQUIP_IDX]:icon(Class.make(ItemSprite, ItemSpriteSheet.WEAPON_HOLDER))
	self.itemButtons[CONSUM_IDX]:icon(Class.make(ItemSprite, ItemSpriteSheet.POTION_HOLDER))
	self.itemButtons[BESTIARY_IDX]:icon(Class.make(ItemSprite, ItemSpriteSheet.MOB_HOLDER))
	self.itemButtons[LORE_IDX]:icon(Class.make(ItemSprite, ItemSpriteSheet.DOCUMENT_HOLDER))

	local ScrollingGridPane = J.ScrollingGridPane
	local grid = Class.make(ScrollingGridPane)
	grid.update = function(g: any)
		ScrollingGridPane.update(g)
		scrollPositions[CatalogTab.currentItemIdx] = g._content._camera.scroll.y
	end
	self.grid = grid
	self:add(grid)
end

function CatalogTab:layout()
	Component.layout(self)

	local perRow = CATALOG_BUTTONS
	local buttonWidth = f32(self:width() / perRow)

	for i = 0, CATALOG_BUTTONS - 1 do
		self.itemButtons[i]:setRect(
			f32(self.x + f32((i % perRow) * buttonWidth)),
			self.y + (i // perRow) * ITEM_HEIGHT,
			buttonWidth,
			ITEM_HEIGHT
		)
		J.PixelScene.align(self.itemButtons[i])
	end

	local last = self.itemButtons[CATALOG_BUTTONS - 1]
	self.grid:setRect(self.x, f32(last:bottom() + 1), self._width, f32(f32(self._height - last:height()) - 1))
end

-- "_title_ (seen/total)" and its variants
local function counted(pre: string, seen: number, total: number, post: string): string
	return pre .. " (" .. seen .. "/" .. total .. ")" .. post
end

function CatalogTab:updateList()
	local Messages, Catalog, Bestiary, Document, Window = J.Messages, J.Catalog, J.Bestiary, J.Document, J.Window
	local grid = self.grid

	grid:clear()

	for i = 0, CATALOG_BUTTONS - 1 do
		if i == CatalogTab.currentItemIdx then
			self.itemButtons[i]:icon():color(Window.TITLE_COLOR)
		else
			self.itemButtons[i]:icon():resetColor()
		end
	end

	grid:scrollTo(0, 0)

	if CatalogTab.currentItemIdx == EQUIP_IDX then
		local totalItems = 0
		local totalSeen = 0
		for _, catalog in Catalog.equipmentCatalogs do
			totalItems += catalog:totalItems()
			totalSeen += catalog:totalSeen()
		end
		grid:addHeader(counted("_" .. Messages.get(self, "title_equipment") .. "_", totalSeen, totalItems, ""), 9, true)

		for _, catalog in Catalog.equipmentCatalogs do
			grid:addHeader(
				counted(
					"_" .. Messages.titleCase(catalog:title()) .. "_",
					catalog:totalSeen(),
					catalog:totalItems(),
					":"
				)
			)
			addGridItems(grid, catalog:items())
		end
	elseif CatalogTab.currentItemIdx == CONSUM_IDX then
		local totalItems = 0
		local totalSeen = 0
		for _, catalog in Catalog.consumableCatalogs do
			totalItems += catalog:totalItems()
			totalSeen += catalog:totalSeen()
		end
		grid:addHeader(
			counted("_" .. Messages.get(self, "title_consumables") .. "_", totalSeen, totalItems, ""),
			9,
			true
		)

		for _, catalog in Catalog.consumableCatalogs do
			grid:addHeader(
				counted(
					"_" .. Messages.titleCase(catalog:title()) .. "_",
					catalog:totalSeen(),
					catalog:totalItems(),
					":"
				)
			)
			addGridItems(grid, catalog:items())
		end
	elseif CatalogTab.currentItemIdx == BESTIARY_IDX then
		local totalItems = 0
		local totalSeen = 0
		for _, bestiary in Bestiary.values() do
			totalItems += bestiary:totalEntities()
			totalSeen += bestiary:totalSeen()
		end
		grid:addHeader(counted("_" .. Messages.get(self, "title_bestiary") .. "_", totalSeen, totalItems, ""), 9, true)

		for _, bestiary in Bestiary.values() do
			grid:addHeader(
				counted(
					"_" .. Messages.titleCase(bestiary:title()) .. "_",
					bestiary:totalSeen(),
					bestiary:totalEntities(),
					":"
				)
			)
			addGridEntities(grid, bestiary:entities())
		end
	else
		local totalItems = 0
		local totalSeen = 0
		for _, doc in Document.values() do
			if not doc:isLoreDoc() then
				continue
			end
			for _, page in doc:pageNames() do
				totalItems += 1
				if doc:isPageFound(page) then
					totalSeen += 1
				end
			end
		end
		grid:addHeader(counted("_" .. Messages.get(self, "title_lore") .. "_", totalSeen, totalItems, ""), 9, true)

		for _, doc in Document.values() do
			if not doc:isLoreDoc() then
				continue
			end

			for _, page in doc:pageNames() do
				totalItems += 1
				if doc:isPageFound(page) then
					totalSeen += 1
				end
			end
		end
		for _, doc in Document.values() do
			if not doc:isLoreDoc() then
				continue
			end
			totalItems = 0
			totalSeen = 0
			for _, page in doc:pageNames() do
				totalItems += 1
				if doc:isPageFound(page) then
					totalSeen += 1
				end
			end
			if not doc:anyPagesFound() then
				grid:addHeader(counted("_???_", totalSeen, totalItems, ":"))
			else
				grid:addHeader(counted("_" .. Messages.titleCase(doc:title()) .. "_", totalSeen, totalItems, ":"))
			end
			addGridDocuments(grid, doc)
		end
	end

	local last = self.itemButtons[CATALOG_BUTTONS - 1]
	grid:setRect(self.x, f32(last:bottom() + 1), self._width, f32(f32(self._height - last:height()) - 1))

	grid:scrollTo(0, scrollPositions[CatalogTab.currentItemIdx])
end

-- the window a grid item opens: through GameScene in a game, on the scene elsewhere
local function showWindow(wnd: any)
	local ShatteredPixelDungeon = J.ShatteredPixelDungeon
	if Class.isA(ShatteredPixelDungeon.scene(), J.GameScene) then
		J.GameScene.show(wnd)
	else
		ShatteredPixelDungeon.scene():addToFront(wnd)
	end
end

--also includes item-like things such as enchantments, glyphs, curses.
addGridItems = function(grid: any, classes: any)
	local Catalog, Messages, Reflection = J.Catalog, J.Messages, J.Reflection
	local ItemSprite, ItemSpriteSheet = J.ItemSprite, J.ItemSpriteSheet
	for _, itemClass in classes do
		local seen = Catalog.isSeen(itemClass)
		local sprite = nil
		local secondIcon = nil
		local title = ""
		local desc = ""

		if Class.extends(itemClass, J.Item) then
			local item = Reflection.newInstance(itemClass)

			if seen then
				-- selene: allow(if_same_then_else)
				if Class.isA(item, J.Ring) then
					item:anonymize()
				elseif Class.isA(item, J.Potion) then
					item:anonymize()
				elseif Class.isA(item, J.Scroll) then
					item:anonymize()
				end
			end

			sprite = Class.make(ItemSprite, item._image, if seen then item:glowing() else nil)
			if not seen then
				if Class.isA(item, J.ExoticPotion) then
					sprite:frame(ItemSpriteSheet.POTION_CRIMSON)
				end
				sprite:lightness(0)
				title = "???"
				desc = Messages.get(CatalogTab, "not_seen_item")
				desc ..= "\n\n" .. Messages.get(item, "discover_hint")
			else
				title = Messages.titleCase(item:name())
				--some items don't include direct stats, generally when they're not applicable
				if Class.isA(item, J.ClassArmor) or Class.isA(item, J.SpiritBow) then
					desc ..= item:desc()
				else
					desc ..= item:info()
				end

				if Catalog.useCount(itemClass) > 1 then
					local key
					if item:isUpgradable() or Class.isA(item, J.Artifact) then
						key = "upgrade_count"
					elseif Class.isA(item, J.Trinket) then
						key = "trinket_count"
					elseif Class.isA(item, J.Gold) then
						key = "gold_count"
					elseif Class.isA(item, J.EnergyCrystal) then
						key = "energy_count"
					else
						key = "use_count"
					end
					desc ..= "\n\n" .. Messages.get(CatalogTab, key, Catalog.useCount(itemClass))
				end

				--mage's staff normally has 2 pixels extra at the top for particle effects, we chop that off here
				if Class.isA(item, J.MagesStaff) then
					local frame = sprite:frame()
					frame.top = f32(frame.top + f32(frame:height() / 8))
					sprite:frame(frame)
				end

				if item.icon ~= -1 then
					secondIcon = Class.make(J.Image, J.Assets.Sprites.ITEM_ICONS)
					secondIcon:frame(ItemSpriteSheet.Icons.film:get(item.icon))
				end
			end
		elseif Class.extends(itemClass, J.Weapon.Enchantment) then
			local ench = Reflection.newInstance(itemClass)

			if seen then
				sprite = Class.make(ItemSprite, ItemSpriteSheet.WORN_SHORTSWORD, ench:glowing())
				title = Messages.titleCase(ench:name())
				desc = ench:desc()
			else
				sprite = Class.make(ItemSprite, ItemSpriteSheet.WORN_SHORTSWORD)
				sprite:lightness(0)
				title = "???"
				desc = Messages.get(CatalogTab, "not_seen_enchantment")
				desc ..= "\n\n" .. Messages.get(ench, "discover_hint")
			end
		elseif Class.extends(itemClass, J.Armor.Glyph) then
			local glyph = Reflection.newInstance(itemClass)

			if seen then
				sprite = Class.make(ItemSprite, ItemSpriteSheet.ARMOR_CLOTH, glyph:glowing())
				title = Messages.titleCase(glyph:name())
				desc = glyph:desc()
			else
				sprite = Class.make(ItemSprite, ItemSpriteSheet.ARMOR_CLOTH)
				sprite:lightness(0)
				title = "???"
				desc = Messages.get(CatalogTab, "not_seen_glyph")
				desc ..= "\n\n" .. Messages.get(glyph, "discover_hint")
			end
		end

		local finalTitle = title
		local finalDesc = desc
		local gridItem = Class.make(J.ScrollingGridPane.GridItem, sprite)
		gridItem.onClick = function(it: any, x: number, y: number): boolean
			if it:inside(x, y) then
				playClick(0.7, 0.7, 1.2)
				local icon = Class.make(ItemSprite)
				icon:copy(it.icon)
				showWindow(Class.make(J.WndJournalItem, icon, finalTitle, finalDesc))
				return true
			else
				return false
			end
		end
		if secondIcon ~= nil then
			gridItem:addSecondIcon(secondIcon)
		end
		if not seen then
			gridItem:hardLightBG(2, 1, 2)
		end
		grid:addItem(gridItem)
	end
end

addGridEntities = function(grid: any, classes: any)
	local Bestiary, Messages, Reflection, TerrainFeaturesTilemap =
		J.Bestiary, J.Messages, J.Reflection, J.TerrainFeaturesTilemap
	for _, entityCls in classes do
		local seen = Bestiary.isSeen(entityCls)
		local mob = nil
		local icon = nil
		local title = nil
		local desc = nil

		if Class.extends(entityCls, J.Mob) then
			mob = Reflection.newInstance(entityCls)

			if Class.isA(mob, J.Mimic) or Class.isA(mob, J.Pylon) or Class.isA(mob, J.CrystalSpire) then
				mob.alignment = J.Char.Alignment.ENEMY
			end
			local Ward = J.WandOfWarding.Ward
			if Class.isA(mob, Ward) then
				if Class.isA(mob, Ward.WardSentry) then
					mob:upgrade(3)
					mob:upgrade(3)
					mob:upgrade(3)
					mob:upgrade(3)
				else
					mob:upgrade(0)
				end
			end

			local sprite = mob:sprite_()
			sprite:idle()

			icon = Class.make(J.Image, sprite)
			if seen then
				title = Messages.titleCase(mob:name())
				desc = mob:description()
				if Bestiary.encounterCount(entityCls) > 1 then
					desc ..= "\n\n" .. Messages.get(CatalogTab, "enemy_count", Bestiary.encounterCount(entityCls))
				end
			else
				icon:lightness(0)
				title = "???"
				if Class.isA(mob, J.WandOfRegrowth.Lotus) then
					desc = Messages.get(CatalogTab, "not_seen_plant")
				elseif mob.alignment == J.Char.Alignment.ENEMY then
					desc = Messages.get(CatalogTab, "not_seen_enemy")
				else
					desc = Messages.get(CatalogTab, "not_seen_ally")
				end
				desc ..= "\n\n" .. Messages.get(mob, "discover_hint")
			end

			--we have to clip the bounds of the sprite if it is too large
			if icon:width() >= 17 or icon:height() >= 17 then
				local frame = icon:frame()

				local wShrink = f32(frame:width() * f32(1 - f32(17 / icon:width())))
				if wShrink > 0 then
					frame.left = f32(frame.left + f32(wShrink / 2))
					frame.right = f32(frame.right - f32(wShrink / 2))
				end
				local hShrink = f32(frame:height() * f32(1 - f32(17 / icon:height())))
				if hShrink > 0 then
					frame.top = f32(frame.top + f32(hShrink / 2))
					frame.bottom = f32(frame.bottom - f32(hShrink / 2))
				end
				icon:frame(frame)
			end
		elseif Class.extends(entityCls, J.Trap) then
			local trap = Reflection.newInstance(entityCls)
			icon = TerrainFeaturesTilemap.getTrapVisual(trap)

			if seen then
				title = Messages.titleCase(trap:name())
				desc = trap:desc()
				if Bestiary.encounterCount(entityCls) > 1 then
					desc ..= "\n\n" .. Messages.get(CatalogTab, "trap_count", Bestiary.encounterCount(entityCls))
				end
			else
				icon:lightness(0)
				title = "???"
				desc = Messages.get(CatalogTab, "not_seen_trap")
				desc ..= "\n\n" .. Messages.get(trap, "discover_hint")
			end
		elseif Class.extends(entityCls, J.Plant) then
			local plant = Reflection.newInstance(entityCls)
			icon = TerrainFeaturesTilemap.getPlantVisual(plant)

			if seen then
				title = Messages.titleCase(plant:name())
				desc = plant:desc()
				if Bestiary.encounterCount(entityCls) > 1 then
					desc ..= "\n\n" .. Messages.get(CatalogTab, "plant_count", Bestiary.encounterCount(entityCls))
				end
			else
				icon:lightness(0)
				title = "???"
				desc = Messages.get(CatalogTab, "not_seen_plant")
				desc ..= "\n\n" .. Messages.get(plant, "discover_hint")
			end
		end

		local finalMob = mob
		local finalTitle = title
		local finalDesc = desc
		local gridItem = Class.make(J.ScrollingGridPane.GridItem, icon)
		gridItem.onClick = function(it: any, x: number, y: number): boolean
			if it:inside(x, y) then
				playClick(0.7, 0.7, 1.2)
				local image
				if seen and finalMob ~= nil then
					image = finalMob:sprite_()
				else
					image = Class.make(J.Image, icon)
				end

				showWindow(Class.make(J.WndJournalItem, image, finalTitle, finalDesc))

				return true
			else
				return false
			end
		end
		if not seen then
			gridItem:hardLightBG(2, 1, 2)
		end
		grid:addItem(gridItem)
	end
end

addGridDocuments = function(grid: any, doc: any)
	local Messages, PixelScene = J.Messages, J.PixelScene
	for _, page in doc:pageNames() do
		local sprite = doc:pageSprite(page)

		local seen = doc:isPageFound(page)
		local read = doc:isPageRead(page)

		if not seen then
			sprite:lightness(0)
		end

		local gridItem = Class.make(J.ScrollingGridPane.GridItem, sprite)
		gridItem.onClick = function(it: any, x: number, y: number): boolean
			if it:inside(x, y) then
				playClick(0.7, 0.7, 1.2)
				local image = Class.make(J.Image, it.icon)
				if seen then
					showWindow(Class.make(J.WndStory, image, doc:pageTitle(page), doc:pageBody(page)))

					doc:readPage(page)
					it:hardLightBG(1, 1, 1)
				else
					showWindow(
						Class.make(
							J.WndJournalItem,
							image,
							"???",
							Messages.get(CatalogTab, "not_seen_lore") .. "\n\n" .. doc:discoverHint()
						)
					)
				end
				return true
			else
				return false
			end
		end

		if seen then
			local text = Class.make(J.BitmapText, tostring(doc:pageIdx(page) + 1), PixelScene.pixelFont)
			text:measure()
			gridItem:addSecondIcon(text)
			if not read then
				gridItem:hardLightBG(0.6, 1, 2)
			end
		else
			gridItem:hardLightBG(2.2, 1, 2.2)
		end
		grid:addItem(gridItem)
	end
end

-- ---------------- BadgesTab ----------------

BadgesTab.global = false

function BadgesTab:createChildren()
	local Messages, Dungeon, Badges, RedButton, Icons = J.Messages, J.Dungeon, J.Badges, J.RedButton, J.Icons
	local tab = self

	if Dungeon.hero ~= nil then
		self.btnLocal = Class.make(RedButton, Messages.get(self, "this_run"))
		self.btnLocal.onClick = function(b: any)
			RedButton.onClick(b)
			BadgesTab.global = false
			tab:updateList()
		end
		self.btnLocal:icon(Icons.BADGES:get())
		self:add(self.btnLocal)

		self.btnGlobal = Class.make(RedButton, Messages.get(self, "overall"))
		self.btnGlobal.onClick = function(b: any)
			RedButton.onClick(b)
			BadgesTab.global = true
			tab:updateList()
		end
		self.btnGlobal:icon(Icons.BADGES:get())
		self:add(self.btnGlobal)

		if Badges.filterReplacedBadges(false):size() <= 8 then
			self.badgesLocal = Class.make(J.BadgesList, false)
		else
			self.badgesLocal = Class.make(J.BadgesGrid, false)
		end
		self:add(self.badgesLocal)
	else
		self.title = J.PixelScene.renderTextBlock(Messages.get(self, "title_main_menu"), 9)
		self.title:hardlight(J.Window.TITLE_COLOR)
		self:add(self.title)
	end

	self.badgesGlobal = Class.make(J.BadgesGrid, true)
	self:add(self.badgesGlobal)
end

function BadgesTab:layout()
	Component.layout(self)

	local x, y, width, height = self.x, self.y, self._width, self._height
	if self.btnLocal ~= nil then
		self.btnLocal:setRect(x, y, f32(width / 2), 18)
		self.btnGlobal:setRect(f32(x + f32(width / 2)), y, f32(width / 2), 18)

		self.badgesLocal:setRect(x, y + 20, width, height - 20)
		self.badgesGlobal:setRect(x, y + 20, width, height - 20)
	else
		local title = self.title
		title:setPos(f32(x + f32((width - title:width()) / 2)), f32(y + f32((12 - title:height()) / 2)))

		self.badgesGlobal:setRect(x, y + 14, width, height - 14)
	end
end

function BadgesTab:updateList()
	local Window = J.Window
	if self.btnLocal ~= nil then
		local global = BadgesTab.global
		self.badgesLocal.visible = not global
		self.badgesLocal.active = not global
		self.badgesGlobal.visible = global
		self.badgesGlobal.active = global

		self.btnLocal:textColor(if global then Window.WHITE else Window.TITLE_COLOR)
		self.btnGlobal:textColor(if global then Window.TITLE_COLOR else Window.WHITE)
	else
		self.badgesGlobal.visible = true
		self.badgesGlobal.active = true
	end
end

return WndJournal
