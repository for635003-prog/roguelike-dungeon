-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/journal/Guidebook.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Guidebook = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.journal.Guidebook", Item)

function Guidebook:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.MASTERY or 0
end

function Guidebook:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		return self:doPickUp(hero, hero.pos)
	end
	local Document = J.Document
	local guide = Document.ADVENTURERS_GUIDE
	guide:findPage(Document.GUIDE_INTRO)
	guide:findPage(Document.GUIDE_EXAMINING)
	guide:findPage(Document.GUIDE_SURPRISE_ATKS)
	guide:findPage(Document.GUIDE_IDING)
	guide:findPage(Document.GUIDE_FOOD)
	guide:findPage(Document.GUIDE_ALCHEMY)
	guide:findPage(Document.GUIDE_DIEING)

	local GameScene = J.GameScene
	local Messages = J.Messages
	local GLog = J.GLog
	GameScene.pickUpJournal(self, pos)
	--we do this here so the pickup message appears before the tutorial text
	J.GameLog.wipe()
	GLog.i(Messages.capitalize(Messages.get(J.Hero, "you_now_have", self:name())))
	if J.SPDSettings.interfaceSize() == 0 then
		GLog.p(Messages.get(J.GameScene, "tutorial_guidebook_mobile"))
	else
		local KeyBindings = J.KeyBindings
		GLog.p(
			Messages.get(
				J.GameScene,
				"tutorial_guidebook_desktop",
				KeyBindings.getKeyName(
					KeyBindings.getFirstKeyForAction(J.SPDAction.JOURNAL, J.ControllerHandler.isControllerConnected())
				)
			)
		)
	end
	GameScene.flashForDocument(guide, Document.GUIDE_INTRO)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ITEM)
	hero:spendAndNext(self:pickupDelay())
	return true
end

function Guidebook:isUpgradable(): boolean
	return false
end

function Guidebook:isIdentified(): boolean
	return true
end

return Guidebook
