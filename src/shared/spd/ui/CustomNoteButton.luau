-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/CustomNoteButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested windows are fields of this module: WndNoteTypeSelect and WndDepthSelect (private
-- inner classes, marked inner: their constructors take the button first, `outer`, as Java's
-- hidden reference), WndItemtypeSelect and CustomNoteWindow (static). The anonymous RedButtons,
-- ItemButtons, WndTextInputs, WndOptions and the WndBag.ItemSelector are instances of their
-- classes with the overriding methods assigned (docs/PORTING.md section 3). The private static
-- NOTE_SELECT_INSTANCE is `CustomNoteButton.NOTE_SELECT_INSTANCE`; Component's `width`/`height`
-- fields are `_width`/`_height`, a Window's `width`/`height` keep their names.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local IconButton = J.IconButton
local CustomNoteButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.CustomNoteButton", IconButton)

local P = "com.shatteredpixel.shatteredpixeldungeon.ui.CustomNoteButton$"

CustomNoteButton.NOTE_SELECT_INSTANCE = nil :: any

local addNote

--this is contained in its own class as custom notes have a lot of messy window UI logic
function CustomNoteButton:init()
	IconButton.init(self, J.Icons.PLUS:get())

	--the anonymous WndBag.ItemSelector field
	local itemSelector = Class.make(J.WndBag.ItemSelector)
	function itemSelector.textPrompt(_self: any): string
		return J.Messages.get(CustomNoteButton, "new_inv_prompt")
	end
	function itemSelector.hideAfterSelecting(_self: any): boolean
		return false
	end
	function itemSelector.itemSelectable(_self: any, item: any): boolean
		local Notes = J.Notes
		if Class.isA(item, J.EquipableItem) then
			if Class.isA(item, J.Ring) and Notes.findCustomRecord(Class.of(item)) ~= nil then
				return false
			end
			return item.customNoteID == -1 or Notes.findCustomRecord(item.customNoteID) == nil
		else
			return Notes.findCustomRecord(Class.of(item)) == nil
		end
	end
	function itemSelector.onSelect(_self: any, item: any)
		if item ~= nil then
			local Notes, Messages = J.Notes, J.Messages
			local custom
			if Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand) or Class.isA(item, J.Trinket) then
				custom = Class.make(Notes.CustomRecord, item, "", "")
				custom:assignID()
				item.customNoteID = custom:ID()
			else
				custom = Class.make(Notes.CustomRecord, Class.of(item), "", "")
				custom:assignID()
			end

			addNote(
				nil,
				custom,
				Messages.get(CustomNoteButton, "new_inv"),
				Messages.get(CustomNoteButton, "new_item_title", Messages.titleCase(item:name()))
			)
		end
	end
	self.itemSelector = itemSelector

	self._width = 11
	self._height = 11
end

function CustomNoteButton:onClick()
	IconButton.onClick(self)

	local Notes, Messages, GameScene, Icons = J.Notes, J.Messages, J.GameScene, J.Icons
	if Notes.getRecords(Notes.CustomRecord):size() >= Notes.customRecordLimit() then
		GameScene.show(
			Class.make(
				J.WndTitledMessage,
				Icons.INFO:get(),
				Messages.get(self, "limit_title"),
				Messages.get(self, "limit_text")
			)
		)
		return
	end

	GameScene.show(Class.make(CustomNoteButton.WndNoteTypeSelect, self))
end

function CustomNoteButton:hoverText(): string?
	return J.Messages.get(self, "title")
end

-- ---------------- WndNoteTypeSelect ----------------

local WndOptions = J.WndOptions
local WndNoteTypeSelect = Class.inner(Class.new(P .. "WndNoteTypeSelect", WndOptions))
CustomNoteButton.WndNoteTypeSelect = WndNoteTypeSelect

function WndNoteTypeSelect:init(outer: any)
	self.outer = outer
	local Messages = J.Messages
	WndOptions.init(
		self,
		J.Icons.SCROLL_COLOR:get(),
		Messages.get(CustomNoteButton, "title"),
		Messages.get(CustomNoteButton, "desc"),
		Messages.get(CustomNoteButton, "new_text"),
		Messages.get(CustomNoteButton, "new_floor"),
		Messages.get(CustomNoteButton, "new_inv"),
		Messages.get(CustomNoteButton, "new_type")
	)
	CustomNoteButton.NOTE_SELECT_INSTANCE = self
end

function WndNoteTypeSelect:onSelect(index: number)
	local Messages, GameScene = J.Messages, J.GameScene
	if index == 0 then
		local custom = Class.make(J.Notes.CustomRecord, "", "")
		addNote(
			nil,
			custom,
			Messages.get(CustomNoteButton, "new_text"),
			Messages.get(CustomNoteButton, "new_text_title")
		)
	elseif index == 1 then
		GameScene.show(Class.make(CustomNoteButton.WndDepthSelect, self.outer))
	elseif index == 2 then
		GameScene.selectItem(self.outer.itemSelector)
	else
		GameScene.show(Class.make(CustomNoteButton.WndItemtypeSelect))
	end
end

function WndNoteTypeSelect:hide()
	--do nothing, prevents window closing when user steps back in note creation process
end

function WndNoteTypeSelect:onBackPressed()
	WndOptions.hide(self) --actually hide in this case
	CustomNoteButton.NOTE_SELECT_INSTANCE = nil
end

-- ---------------- WndDepthSelect ----------------

local WndTitledMessage = J.WndTitledMessage
local WndDepthSelect = Class.inner(Class.new(P .. "WndDepthSelect", WndTitledMessage))
CustomNoteButton.WndDepthSelect = WndDepthSelect

function WndDepthSelect:init(outer: any)
	self.outer = outer
	local Messages = J.Messages
	WndTitledMessage.init(
		self,
		J.Icons.STAIRS:get(),
		Messages.get(CustomNoteButton, "new_floor"),
		Messages.get(CustomNoteButton, "new_floor_prompt")
	)

	local top = self.height + 2
	local left = 0

	local wnd = self
	for i = J.Statistics.deepestFloor, 1, -1 do
		if i % 5 == 0 and left > 0 then
			left = 0
			top += 17
		end
		local finalI = i
		local btnDepth = Class.make(J.RedButton, tostring(finalI))
		btnDepth.onClick = function(_btn: any)
			addNote(
				wnd,
				Class.make(J.Notes.CustomRecord, finalI, "", ""),
				Messages.get(CustomNoteButton, "new_floor"),
				Messages.get(CustomNoteButton, "new_floor_title", finalI)
			)
		end
		btnDepth:setRect(left, top, 23, 16)
		left += 24
		self:add(btnDepth)
	end

	self:resize(self.width, top + (if left == 0 then 0 else 16))
end

-- ---------------- WndItemtypeSelect ----------------

--items are sorted first sorted potions -> scrolls -> rings, and then based on their sprites.
local function itemVisualcomparator(i1: any, i2: any): number
	local i1Idx = i1:image()
	local i2Idx = i2:image()

	if Class.isA(i1, J.Scroll) then
		i1Idx += 1000
	end
	if Class.isA(i1, J.Ring) then
		i1Idx += 2000
	end

	if Class.isA(i2, J.Scroll) then
		i2Idx += 1000
	end
	if Class.isA(i2, J.Ring) then
		i2Idx += 2000
	end

	return i1Idx - i2Idx
end
CustomNoteButton.itemVisualcomparator = itemVisualcomparator

local WndItemtypeSelect = Class.new(P .. "WndItemtypeSelect", WndTitledMessage)
CustomNoteButton.WndItemtypeSelect = WndItemtypeSelect

function WndItemtypeSelect:init()
	local Messages, Notes, Reflection = J.Messages, J.Notes, J.Reflection
	WndTitledMessage.init(
		self,
		J.Icons.SCROLL_COLOR:get(),
		Messages.get(CustomNoteButton, "new_type"),
		Messages.get(CustomNoteButton, "new_type_prompt")
	)

	local top = self.height + 2
	local left = 0

	local Category = J.Generator.Category
	local items = Class.make(J.ArrayList)
	for _, potionCls in Category.POTION.classes do
		items:add(Reflection.newInstance(potionCls))
	end
	for _, potionCls in Category.SCROLL.classes do
		items:add(Reflection.newInstance(potionCls))
	end
	for _, potionCls in Category.RING.classes do
		items:add(Reflection.newInstance(potionCls))
	end
	J.Collections.sort(items, itemVisualcomparator)
	local wnd = self
	for _, item in items do
		local itemButton = Class.make(J.ItemButton)
		itemButton.onClick = function(_btn: any)
			addNote(
				wnd,
				Class.make(Notes.CustomRecord, Class.of(item), "", ""),
				Messages.get(CustomNoteButton, "new_type"),
				Messages.get(CustomNoteButton, "new_item_title", Messages.titleCase(item:name()))
			)
		end
		itemButton:item(item)
		itemButton:setRect(left, top, 19, 19)
		self:add(itemButton)

		if Notes.findCustomRecord(Class.of(item)) ~= nil then
			itemButton._slot:enable(false)
		end

		left += 20
		if left >= self.width - 19 then
			top += 20
			left = 0
		end
	end
	if left > 0 then
		top += 20
		left = 0
	end

	self:resize(self.width, top)
end

-- ---------------- CustomNoteWindow ----------------

local WndJournalItem = J.WndJournalItem
local CustomNoteWindow = Class.new(P .. "CustomNoteWindow", WndJournalItem)
CustomNoteButton.CustomNoteWindow = CustomNoteWindow

function CustomNoteWindow:init(rec: any, parentWindow: any)
	WndJournalItem.init(self, rec:icon(), rec:title(), rec:desc())

	local Messages, GameScene, RedButton = J.Messages, J.GameScene, J.RedButton
	local wnd = self

	local title = Class.make(RedButton, Messages.get(CustomNoteWindow, "edit_title"))
	title.onClick = function(_btn: any)
		local input = Class.make(
			J.WndTextInput,
			Messages.get(CustomNoteWindow, "edit_title"),
			"",
			rec:title(),
			50,
			false,
			Messages.get(CustomNoteWindow, "confirm"),
			Messages.get(CustomNoteWindow, "cancel")
		)
		input.onSelect = function(_input: any, positive: boolean, text: string)
			if positive and text ~= "" then
				rec:editText(text, rec:desc())
				wnd:hide()
				local WndUseItem = J.WndUseItem
				if Class.isA(parentWindow, WndUseItem) then
					local newParent = Class.make(WndUseItem, parentWindow.owner, parentWindow.item)
					GameScene.show(newParent)
					GameScene.show(Class.make(CustomNoteWindow, rec, newParent))
				else
					GameScene.show(Class.make(CustomNoteWindow, rec, parentWindow))
				end
			end
		end
		GameScene.show(input)
	end
	self:add(title)
	title:setRect(0, math.min(self.height + 2, J.PixelScene.uiCamera.height - 50), self.width // 2 - 1, 16)

	local editBodyText = if rec:desc() == ""
		then Messages.get(CustomNoteWindow, "add_text")
		else Messages.get(CustomNoteWindow, "edit_text")
	local body = Class.make(RedButton, editBodyText)
	body.onClick = function(_btn: any)
		local input = Class.make(
			J.WndTextInput,
			editBodyText,
			"",
			rec:desc(),
			500,
			true,
			Messages.get(CustomNoteWindow, "confirm"),
			Messages.get(CustomNoteWindow, "cancel")
		)
		input.onSelect = function(_input: any, positive: boolean, text: string)
			if positive then
				rec:editText(rec:title(), text)
				wnd:hide()
				GameScene.show(Class.make(CustomNoteWindow, rec, parentWindow))
			end
		end
		GameScene.show(input)
	end
	self:add(body)
	body:setRect(title:right() + 2, title:top(), self.width // 2 - 1, 16)

	local delete = Class.make(RedButton, Messages.get(CustomNoteWindow, "delete"))
	delete.onClick = function(_btn: any)
		local options = Class.make(
			J.WndOptions,
			J.Icons.WARNING:get(),
			Messages.get(CustomNoteWindow, "delete"),
			Messages.get(CustomNoteWindow, "delete_warn"),
			Messages.get(CustomNoteWindow, "confirm"),
			Messages.get(CustomNoteWindow, "cancel")
		)
		options.onSelect = function(_options: any, index: number)
			if index == 0 then
				J.Notes.remove(rec)
				wnd:hide()
				if Class.isA(parentWindow, J.WndJournal) or parentWindow == nil then
					J.ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndJournal))
				elseif Class.isA(parentWindow, J.WndUseItem) then
					GameScene.show(Class.make(J.WndUseItem, parentWindow.owner, parentWindow.item))
				end
			end
		end
		GameScene.show(options)
	end
	self:add(delete)
	delete:setRect(0, title:bottom() + 1, self.width, 16)

	self:resize(self.width, Jm.toInt(delete:bottom()))
end

function CustomNoteWindow:useHighlighting(): boolean
	return false
end

-- ---------------- addNote ----------------

addNote = function(parentWindow: any, note: any, promptTitle: string, prompttext: string)
	local Messages = J.Messages
	local input = Class.make(
		J.WndTextInput,
		promptTitle,
		prompttext,
		"",
		50,
		false,
		Messages.get(CustomNoteWindow, "confirm"),
		Messages.get(CustomNoteWindow, "cancel")
	)
	input.onSelect = function(self: any, positive: boolean, text: string)
		if positive and text ~= "" then
			J.Notes.add(note)
			note:editText(text, "")
			if parentWindow ~= nil then
				parentWindow:hide()
			end
			local WndBag = J.WndBag
			if WndBag.INSTANCE ~= nil then
				WndBag.INSTANCE:hide()
			end
			if CustomNoteButton.NOTE_SELECT_INSTANCE ~= nil then
				CustomNoteButton.NOTE_SELECT_INSTANCE:onBackPressed()
			end
			self:hide()
			local wnd = Class.make(J.WndJournal)
			local ShatteredPixelDungeon = J.ShatteredPixelDungeon
			ShatteredPixelDungeon.scene():addToFront(wnd)
			ShatteredPixelDungeon.scene():addToFront(Class.make(CustomNoteWindow, note, wnd))
		end
	end
	J.GameScene.show(input)
end
CustomNoteButton.addNote = addNote

return CustomNoteButton
