-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ItemJournalButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local IconButton = J.IconButton
local ItemJournalButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ItemJournalButton", IconButton)

function ItemJournalButton:init(item: any, parentWnd: any)
	IconButton.init(self, J.Icons.JOURNAL:get())
	self.item = item
	self.parentWnd = parentWnd
end

function ItemJournalButton:onClick()
	self:customNote()
end

local function addNote(parentWindow: any, note: any, promptTitle: string, prompttext: string)
	local Messages, GameScene = J.Messages, J.GameScene
	local CustomNoteWindow = J.CustomNoteButton.CustomNoteWindow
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
			local Notes = J.Notes
			Notes.add(note)
			note:editText(text, "")
			if parentWindow ~= nil then
				parentWindow:hide()
			end

			self:hide()
			if Class.isA(parentWindow, J.WndUseItem) then
				GameScene.show(Class.make(J.WndUseItem, parentWindow.owner, parentWindow.item))
			end
		end
	end
	GameScene.show(input)
end

function ItemJournalButton:customNote()
	local Notes, Messages, CustomNoteButton = J.Notes, J.Messages, J.CustomNoteButton
	local item = self.item
	local note = nil
	local specific = Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand) or Class.isA(item, J.Trinket)
	if specific then
		note = Notes.findCustomRecord(item.customNoteID)
	else
		note = Notes.findCustomRecord(Class.of(item))
	end
	if note == nil then
		if Notes.getRecords(Notes.CustomRecord):size() >= Notes.customRecordLimit() then
			J.GameScene.show(
				Class.make(
					J.WndTitledMessage,
					J.Icons.INFO:get(),
					Messages.get(CustomNoteButton, "limit_title"),
					Messages.get(CustomNoteButton, "limit_text")
				)
			)
		else
			if specific then
				note = Class.make(Notes.CustomRecord, item, "", "")
				note:assignID()
				item.customNoteID = note:ID()
			else
				note = Class.make(Notes.CustomRecord, Class.of(item), "", "")
				note:assignID()
			end

			addNote(
				self.parentWnd,
				note,
				Messages.get(CustomNoteButton, "new_inv"),
				Messages.get(CustomNoteButton, "new_item_title", Messages.titleCase(item:name()))
			)
		end
	else
		J.GameScene.show(Class.make(CustomNoteButton.CustomNoteWindow, note, self.parentWnd))
	end
end

return ItemJournalButton
