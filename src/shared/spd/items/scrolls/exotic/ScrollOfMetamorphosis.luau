-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfMetamorphosis.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous WndOptions of confirmCancelation is made with Class.makeWith. The static nested
-- windows WndMetamorphChoose and WndMetamorphReplace extend Window, which is not this module's
-- superclass: they are made by the static initializer. WndMetamorphReplace's two constructors (the
-- one with no arguments restores the window) are one init told apart by the argument count.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local ExoticScroll = J.ExoticScroll
local ScrollOfMetamorphosis =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfMetamorphosis", ExoticScroll)

ScrollOfMetamorphosis.identifiedByUse = false

function ScrollOfMetamorphosis:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_METAMORPH

	self.talentFactor = 2
end

function ScrollOfMetamorphosis:doRead()
	local Item = J.Item
	if not self:isKnown() then
		self:identify()
		Item.curItem = self:detach(Item.curUser.belongings.backpack)
		ScrollOfMetamorphosis.identifiedByUse = true
	else
		ScrollOfMetamorphosis.identifiedByUse = false
	end

	J.GameScene.show(Class.make(ScrollOfMetamorphosis.WndMetamorphChoose))
end

function ScrollOfMetamorphosis.onMetamorph(oldTalent: any, newTalent: any)
	local Item = J.Item
	if Class.isA(Item.curItem, ScrollOfMetamorphosis) then
		Item.curItem:readAnimation()
		J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
	end
	local Speck = J.Speck
	Item.curUser.sprite:emitter():start(Speck.factory(Speck.CHANGE), 0.2, 10)
	J.Transmuting.show(Item.curUser, oldTalent, newTalent)

	local Dungeon = J.Dungeon
	if Dungeon.hero:hasTalent(newTalent) then
		J.Talent.onTalentUpgraded(Dungeon.hero, newTalent)
	end
end

function ScrollOfMetamorphosis:confirmCancelation(chooseWindow: any, byID: boolean)
	local Messages = J.Messages
	local InventoryScroll = J.InventoryScroll
	J.GameScene.show(
		Class.makeWith(
			J.WndOptions,
			{
				onSelect = function(_w: any, index: number)
					-- the original's switch keeps its empty `case 1`
					-- selene: allow(empty_if)
					if index == 0 then
						J.Item.curUser:spendAndNext(J.Scroll.TIME_TO_READ)
						ScrollOfMetamorphosis.identifiedByUse = false
						chooseWindow:hide()
					elseif index == 1 then
						--do nothing
					end
				end,
				onBackPressed = function(_w: any) end,
			},
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:name()),
			if byID
				then Messages.get(InventoryScroll, "warning")
				else Messages.get(ScrollOfMetamorphosis, "cancel_warn"),
			Messages.get(InventoryScroll, "yes"),
			Messages.get(InventoryScroll, "no")
		)
	)
end

-- ---------- WndMetamorphChoose, WndMetamorphReplace ----------

function ScrollOfMetamorphosis.__clinit()
	local Window = J.Window

	local WndMetamorphChoose = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfMetamorphosis$WndMetamorphChoose",
		Window
	)
	ScrollOfMetamorphosis.WndMetamorphChoose = WndMetamorphChoose
	local WndMetamorphReplace = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfMetamorphosis$WndMetamorphReplace",
		Window
	)
	ScrollOfMetamorphosis.WndMetamorphReplace = WndMetamorphReplace

	WndMetamorphChoose.INSTANCE = nil :: any

	function WndMetamorphChoose:init()
		Window.init(self)
		self.pane = nil

		WndMetamorphChoose.INSTANCE = self

		local Dungeon = J.Dungeon
		local Messages = J.Messages
		local top = 0

		local title = Class.make(J.IconTitle, J.Item.curItem)
		title:color(Window.TITLE_COLOR)
		title:setRect(0, 0, 120, 0)
		self:add(title)

		top = title:bottom() + 2

		local text = J.PixelScene.renderTextBlock(Messages.get(ScrollOfMetamorphosis, "choose_desc"), 6)
		text:maxWidth(120)
		text:setPos(0, top)
		self:add(text)

		top = text:bottom() + 2

		local talents = Class.make(J.ArrayList)
		J.Talent.initClassTalents(Dungeon.hero.heroClass, talents, Dungeon.hero.metamorphedTalents)

		for _, tier in talents do
			for _, talent in tier:keySet() do
				tier:put(talent, Dungeon.hero:pointsInTalent(talent))
			end
		end

		local pane = Class.make(J.TalentsPane, J.TalentButton.Mode.METAMORPH_CHOOSE, talents)
		self.pane = pane
		self:add(pane)
		pane:setPos(0, top)
		pane:setSize(120, pane:content():height())
		self:resize(Jm.toInt(pane:width()), Jm.toInt(pane:bottom()))
		pane:setPos(0, top)
	end

	function WndMetamorphChoose:hide()
		Window.hide(self)
		WndMetamorphChoose.INSTANCE = nil
	end

	function WndMetamorphChoose:onBackPressed()
		if ScrollOfMetamorphosis.identifiedByUse then
			J.Item.curItem:confirmCancelation(self, true)
		else
			Window.onBackPressed(self)
		end
	end

	function WndMetamorphChoose:offset(xOffset: number, yOffset: number)
		Window.offset(self, xOffset, yOffset)
		self.pane:setPos(self.pane:left(), self.pane:top()) --triggers layout
	end

	WndMetamorphReplace.INSTANCE = nil :: any

	-- WndMetamorphReplace() (for window restoring) and WndMetamorphReplace(replacing, tier)
	function WndMetamorphReplace:init(...: any)
		Window.init(self)
		self.replacing = nil
		self.tier = 0
		self.replaceOptions = nil

		if select("#", ...) == 0 then
			local inst = WndMetamorphReplace.INSTANCE
			if inst ~= nil then
				self.replacing = inst.replacing
				self.tier = inst.tier
				self.replaceOptions = inst.replaceOptions
				WndMetamorphReplace.INSTANCE = self
				self:setup(self.replacing, self.tier, self.replaceOptions)
			else
				self:hide()
			end
			return
		end

		local replacing, tier = ...
		local Item = J.Item
		local Dungeon = J.Dungeon
		if not ScrollOfMetamorphosis.identifiedByUse and Class.isA(Item.curItem, ScrollOfMetamorphosis) then
			Item.curItem:detach(Item.curUser.belongings.backpack)
		end
		ScrollOfMetamorphosis.identifiedByUse = false

		WndMetamorphReplace.INSTANCE = self

		self.replacing = replacing
		self.tier = tier

		local options = Class.make(J.LinkedHashMap)
		local curTalentsAtTier = Dungeon.hero.talents:get(tier - 1):keySet()

		for _, cls in J.HeroClass.values() do
			local clsTalents = Class.make(J.ArrayList)
			J.Talent.initClassTalents(cls, clsTalents)

			local clsTalentsAtTier = clsTalents:get(tier - 1):keySet()
			local replacingIsInSet = false
			for _, talent in clsTalentsAtTier:toArray() do
				if talent == replacing then
					replacingIsInSet = true
					break
				else
					if curTalentsAtTier:contains(talent) then
						clsTalentsAtTier:remove(talent)
					end
				end
			end
			if not replacingIsInSet and not clsTalentsAtTier:isEmpty() then
				options:put(J.Random.element(clsTalentsAtTier), Dungeon.hero:pointsInTalent(replacing))
			end
		end

		self.replaceOptions = options
		self:setup(replacing, tier, options)
	end

	function WndMetamorphReplace:setup(_replacing: any, tier: number, replaceOptions: any)
		local top = 0

		local title = Class.make(J.IconTitle, J.Item.curItem)
		title:color(Window.TITLE_COLOR)
		title:setRect(0, 0, 120, 0)
		self:add(title)

		top = title:bottom() + 2

		local text = J.PixelScene.renderTextBlock(J.Messages.get(ScrollOfMetamorphosis, "replace_desc"), 6)
		text:maxWidth(120)
		text:setPos(0, top)
		self:add(text)

		top = text:bottom() + 2

		local optionsPane =
			Class.make(J.TalentsPane.TalentTierPane, replaceOptions, tier, J.TalentButton.Mode.METAMORPH_REPLACE)
		self:add(optionsPane)
		optionsPane.title:text(" ")
		optionsPane:setPos(0, top)
		optionsPane:setSize(120, optionsPane:height())
		self:resize(Jm.toInt(optionsPane:width()), Jm.toInt(optionsPane:bottom()))

		self:resize(120, Jm.toInt(optionsPane:bottom()))
	end

	function WndMetamorphReplace:hide()
		Window.hide(self)
		if WndMetamorphReplace.INSTANCE == self then
			WndMetamorphReplace.INSTANCE = nil
		end
	end

	function WndMetamorphReplace:onBackPressed()
		if Class.isA(J.Item.curItem, ScrollOfMetamorphosis) then
			J.Item.curItem:confirmCancelation(self, false)
		else
			Window.onBackPressed(self)
		end
	end
end

return ScrollOfMetamorphosis
