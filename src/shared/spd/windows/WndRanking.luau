-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndRanking.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private inner classes (RankingTab, StatsTab, TalentsTab, ItemsTab, WndVaultItems, BadgesTab,
-- ChallengesTab, ItemButton, QuickSlotButton) read their window: each is a field of this module
-- whose constructor takes the window first (`outer`), as WndTabbed's tabs (docs/PORTING.md section
-- 9); `width` inside the groups is the window's. The private createControls is a method.
-- `NumberFormat.getInstance( Messages.locale())` is WndScoreBreakdown.numberFormat (English). The
-- inner QuickSlotButton's field `item` is ItemSlot's `_item`, which holds the same item;
-- ItemButton's `item`, `slot`, `name` and `bg` keep their names. Layout arithmetic is in Jm.f32, as
-- Java's floats.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndTabbed = J.WndTabbed
local WndRanking = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndRanking", WndTabbed)

local P = "com.shatteredpixel.shatteredpixeldungeon.windows.WndRanking$"

local WIDTH = 115
local HEIGHT = 144

local INSTANCE: any = nil

local function numberFormat(n: number): string
	return J.WndScoreBreakdown.numberFormat(n)
end

function WndRanking:init(rec: any)
	WndTabbed.init(self)
	self:resize(WIDTH, HEIGHT)

	if INSTANCE ~= nil then
		INSTANCE:hide()
	end
	INSTANCE = self

	self.gameID = rec.gameID
	self.record = rec

	local ok, err = pcall(function()
		J.Badges.loadGlobal()
		J.Rankings.INSTANCE:loadGameData(rec)
		self:createControls()
	end)
	if not ok then
		if Jm.catches(err) then
			J.Game.reportException("RuntimeException: Rankings Display Failed! " .. tostring(err))
			J.Dungeon.hero = nil
			self:createControls()
		else
			error(err, 0)
		end
	end
end

function WndRanking:destroy()
	WndTabbed.destroy(self)
	if INSTANCE == self then
		INSTANCE = nil
	end
end

function WndRanking:createControls()
	local Icons, Dungeon = J.Icons, J.Dungeon
	if Dungeon.hero ~= nil then
		local icons = J.JArray.of(Icons.RANKINGS, Icons.TALENT, Icons.BACKPACK_LRG, Icons.BADGES, Icons.CHALLENGE_COLOR)
		local pages = J.JArray.of(
			Class.make(WndRanking.StatsTab, self),
			Class.make(WndRanking.TalentsTab, self),
			Class.make(WndRanking.ItemsTab, self),
			Class.make(WndRanking.BadgesTab, self)
		)
		pages.length = 5
		if Dungeon.challenges ~= 0 then
			pages[4] = Class.make(WndRanking.ChallengesTab, self)
		end

		for i = 0, pages.length - 1 do
			if pages[i] == nil then
				break
			end

			self:add(pages[i])

			local tab = Class.make(WndRanking.RankingTab, self, icons[i], pages[i])
			self:add(tab)
		end

		self:layoutTabs()

		self:select(0)
	else
		local tab = Class.make(WndRanking.StatsTab, self)
		self:add(tab)
	end
end

-- ---------------- RankingTab ----------------

local IconTab = WndTabbed.IconTab
local RankingTab = Class.new(P .. "RankingTab", IconTab)
WndRanking.RankingTab = RankingTab

function RankingTab:init(outer: any, icon: any, page: any)
	IconTab.init(self, outer, J.Icons.get(icon))
	self.page = page
end

function RankingTab:select(value: boolean)
	IconTab.select(self, value)
	if self.page ~= nil then
		self.page.visible = self.selected
		self.page.active = self.selected
	end
end

-- ---------------- StatsTab ----------------

local Group = J.Group
local StatsTab = Class.new(P .. "StatsTab", Group)
WndRanking.StatsTab = StatsTab

function StatsTab:init(outer: any)
	Group.init(self)
	self.outer = outer
	-- field initializer
	self.GAP = 4

	local PixelScene, Messages, Icons, RedButton, IconButton =
		J.PixelScene, J.Messages, J.Icons, J.RedButton, J.IconButton
	local Dungeon, Statistics, Window = J.Dungeon, J.Statistics, J.Window
	local record = outer.record
	local tab = self

	local heroClass = record.heroClass:name()
	if Dungeon.hero ~= nil then
		heroClass = Dungeon.hero:className()
	end

	local title = Class.make(J.IconTitle)
	title:icon(J.HeroSprite.avatar(record.heroClass, record.armorTier))
	title:label(Messages.upperCase(Messages.get(self, "title", record.herolevel, heroClass)))
	title:color(Window.TITLE_COLOR)
	title:setRect(0, 0, WIDTH, 0)
	self:add(title)

	if Dungeon.hero ~= nil and Dungeon.seed ~= -1 then
		self.GAP -= 1
	end

	local pos = title:bottom() + 1

	local date = PixelScene.renderTextBlock(record.date, 7)
	date:hardlight(0xCCCCCC)
	date:setPos(0, pos)
	self:add(date)

	local version = PixelScene.renderTextBlock(record.version, 7)
	version:hardlight(0xCCCCCC)
	version:setPos(f32(WIDTH - version:width()), pos)
	self:add(version)

	pos = f32(date:bottom() + 5)

	if Dungeon.hero == nil then
		pos = self:statSlot(self, Messages.get(self, "score"), numberFormat(record.score), pos)
		pos = f32(pos + self.GAP)

		local errorIcon = Icons.get(Icons.WARNING)
		errorIcon.y = pos
		self:add(errorIcon)

		local errorText = PixelScene.renderTextBlock(Messages.get(WndRanking, "error"), 6)
		errorText:maxWidth(Jm.toInt(f32(WIDTH - errorIcon:width() - self.GAP)))
		errorText:setPos(
			f32(errorIcon:width() + self.GAP),
			f32(pos + f32(f32(errorIcon:height() - errorText:height()) / 2))
		)
		self:add(errorText)
	else
		pos = self:statSlot(self, Messages.get(self, "score"), numberFormat(Statistics.totalScore), pos)

		local scoreInfo = Class.make(IconButton, Icons.get(Icons.INFO))
		function scoreInfo.onClick(btn: any)
			IconButton.onClick(btn)
			J.ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndScoreBreakdown))
		end
		scoreInfo:setSize(16, 16)
		scoreInfo:setPos(f32(WIDTH - scoreInfo:width()), f32(pos - 10 - self.GAP))
		self:add(scoreInfo)

		pos = f32(pos + self.GAP)

		local hero = Dungeon.hero
		local strBonus = hero:STR() - hero._STR
		if strBonus > 0 then
			pos = self:statSlot(self, Messages.get(self, "str"), hero._STR .. " + " .. strBonus, pos)
		elseif strBonus < 0 then
			pos = self:statSlot(self, Messages.get(self, "str"), hero._STR .. " - " .. -strBonus, pos)
		else
			pos = self:statSlot(self, Messages.get(self, "str"), tostring(hero._STR), pos)
		end
		pos = self:statSlot(self, Messages.get(self, "duration"), numberFormat(Jm.toInt(Statistics.duration)), pos)
		if Statistics.highestAscent == 0 then
			pos = self:statSlot(self, Messages.get(self, "depth"), numberFormat(Statistics.deepestFloor), pos)
		else
			pos = self:statSlot(self, Messages.get(self, "ascent"), numberFormat(Statistics.highestAscent), pos)
		end
		if Dungeon.seed ~= -1 then
			if Dungeon.daily then
				if Dungeon.dailyReplay then
					pos =
						self:statSlot(self, Messages.get(self, "replay_for"), "_" .. Dungeon.customSeedText .. "_", pos)
				else
					pos =
						self:statSlot(self, Messages.get(self, "daily_for"), "_" .. Dungeon.customSeedText .. "_", pos)
				end
			elseif Dungeon.customSeedText ~= "" then
				pos = self:statSlot(self, Messages.get(self, "custom_seed"), "_" .. Dungeon.customSeedText .. "_", pos)
			else
				pos = self:statSlot(self, Messages.get(self, "seed"), J.DungeonSeed.convertToCode(Dungeon.seed), pos)
			end
		else
			pos = f32(pos + (self.GAP + 5))
		end

		pos = f32(pos + self.GAP)

		pos = self:statSlot(self, Messages.get(self, "enemies"), numberFormat(Statistics.enemiesSlain), pos)
		pos = self:statSlot(self, Messages.get(self, "gold"), numberFormat(Statistics.goldCollected), pos)
		pos = self:statSlot(self, Messages.get(self, "food"), numberFormat(Statistics.foodEaten), pos)
		pos = self:statSlot(self, Messages.get(self, "alchemy"), numberFormat(Statistics.itemsCrafted), pos)
	end

	local buttontop = HEIGHT - 16

	if
		Dungeon.hero ~= nil
		and Dungeon.seed ~= -1
		and not Dungeon.daily
		and (J.DeviceCompat.isDebug() or J.Badges.isUnlocked(J.Badges.Badge.VICTORY))
	then
		local SPDSettings, DungeonSeed = J.SPDSettings, J.DungeonSeed
		local icon = Icons.get(Icons.SEED)
		local btnSeed = Class.make(RedButton, Messages.get(self, "copy_seed"))
		function btnSeed.onClick(btn: any)
			RedButton.onClick(btn)
			local options = Class.make(
				J.WndOptions,
				Class.make(J.Image, icon),
				Messages.get(tab, "copy_seed"),
				Messages.get(tab, "copy_seed_desc"),
				Messages.get(tab, "copy_seed_copy"),
				Messages.get(tab, "copy_seed_cancel")
			)
			function options.onSelect(o: any, index: number)
				J.WndOptions.onSelect(o, index)
				if index == 0 then
					SPDSettings.customSeed(DungeonSeed.convertToCode(Dungeon.seed))
					icon:hardlight(1, f32(1.5), f32(0.67))
				end
			end
			J.ShatteredPixelDungeon.scene():addToFront(options)
		end
		if DungeonSeed.convertFromText(SPDSettings.customSeed()) == Dungeon.seed then
			icon:hardlight(1, f32(1.5), f32(0.67))
		end
		btnSeed:icon(icon)
		btnSeed:setRect(0, buttontop, 115, 16)
		self:add(btnSeed)
	end
end

function StatsTab:statSlot(parent: any, label: string, value: string, pos: number): number
	local PixelScene = J.PixelScene
	local size = 7
	local txt
	repeat
		txt = PixelScene.renderTextBlock(label, size)
		size -= 1
	until not (txt:width() >= f32(WIDTH * f32(0.55)))
	txt:setPos(0, f32(pos + f32(f32(6 - txt:height()) / 2)))
	PixelScene.align(txt)
	parent:add(txt)

	size = 7
	repeat
		txt = PixelScene.renderTextBlock(value, size)
		size -= 1
	until not (txt:width() >= f32(WIDTH * f32(0.45)))
	txt:setPos(f32(WIDTH * f32(0.55)), f32(pos + f32(f32(6 - txt:height()) / 2)))
	PixelScene.align(txt)
	parent:add(txt)

	return f32(f32(pos + self.GAP) + txt:height())
end

-- ---------------- TalentsTab ----------------

local TalentsTab = Class.new(P .. "TalentsTab", Group)
WndRanking.TalentsTab = TalentsTab

function TalentsTab:init(outer: any)
	Group.init(self)
	self.outer = outer

	local hero = J.Dungeon.hero

	self._camera = outer._camera

	local tiers = 1
	if hero.lvl >= 6 then
		tiers += 1
	end
	if hero.lvl >= 12 and hero.subClass ~= J.HeroSubClass.NONE then
		tiers += 1
	end
	if hero.lvl >= 20 and hero.armorAbility ~= nil then
		tiers += 1
	end
	while hero.talents:size() > tiers do
		hero.talents:removeAt(hero.talents:size() - 1)
	end

	local p = Class.make(J.TalentsPane, J.TalentButton.Mode.INFO)
	self:add(p)
	p:setPos(0, 0)
	p:setSize(WIDTH, HEIGHT)
	p:setPos(0, 0)
end

-- ---------------- ItemsTab ----------------

local ItemsTab = Class.new(P .. "ItemsTab", Group)
WndRanking.ItemsTab = ItemsTab

function ItemsTab:init(outer: any)
	Group.init(self)
	self.outer = outer
	self.pos = 0

	local Dungeon, PixelScene, QuickSlot = J.Dungeon, J.PixelScene, J.QuickSlot

	local stuff = Dungeon.hero.belongings
	if stuff._weapon ~= nil then
		self:addItem(stuff._weapon)
	end
	if stuff._armor ~= nil then
		self:addItem(stuff._armor)
	end
	if stuff._artifact ~= nil then
		self:addItem(stuff._artifact)
	end
	if stuff._misc ~= nil then
		self:addItem(stuff._misc)
	end
	if stuff._ring ~= nil then
		self:addItem(stuff._ring)
	end

	self.pos = 0

	local slotsActive = 0
	for i = 0, QuickSlot.SIZE - 1 do
		if Dungeon.quickslot:isNonePlaceholder(i) then
			slotsActive += 1
		end
	end

	local trinket = stuff:getItem(J.Trinket)
	if trinket ~= nil then
		slotsActive += 1
	end

	local slotWidth = math.min(28, f32((WIDTH - slotsActive + 1) / slotsActive))

	for i = -1, QuickSlot.SIZE - 1 do
		local item = nil
		if i == -1 then
			item = trinket
		elseif Dungeon.quickslot:isNonePlaceholder(i) then
			item = Dungeon.quickslot:getItem(i)
		end
		if item ~= nil then
			local slot = Class.make(WndRanking.QuickSlotButton, outer, item)

			slot:setRect(self.pos, 120, slotWidth, 23)
			PixelScene.align(slot)

			self:add(slot)

			self.pos = f32(self.pos + f32(slotWidth + 1))
		end
	end

	local crystal = Dungeon.hero.belongings:getItem(J.EscapeCrystal)
	if crystal ~= nil then
		local IconButton = J.IconButton
		local vaultInv = Class.make(IconButton, Class.make(J.ItemSprite, J.ItemSpriteSheet.ESCAPE))
		function vaultInv.onClick(_btn: any)
			local items = crystal.storedItems
			crystal:restoreHeroBelongings(Dungeon.hero, nil)
			crystal.storedItems = items --want to preserve this
			J.ShatteredPixelDungeon.scene():addToFront(Class.make(WndRanking.WndVaultItems, outer))
		end
		vaultInv:setRect(outer.width - 16, 2, 16, 16)
		self:add(vaultInv)
	end
end

function ItemsTab:addItem(item: any)
	local slot = Class.make(WndRanking.ItemButton, self.outer, item)
	slot:setRect(0, self.pos, self.outer.width, WndRanking.ItemButton.HEIGHT)
	self:add(slot)

	self.pos = f32(self.pos + f32(slot:height() + 1))
end

-- ---------------- WndVaultItems ----------------

local Window = J.Window
local WndVaultItems = Class.new(P .. "WndVaultItems", Window)
WndRanking.WndVaultItems = WndVaultItems

function WndVaultItems:init(outer: any)
	Window.init(self)
	self.outer = outer
	self:resize(WIDTH, HEIGHT)
	self:add(Class.make(WndRanking.ItemsTab, outer))
end

-- ---------------- BadgesTab ----------------

local BadgesTab = Class.new(P .. "BadgesTab", Group)
WndRanking.BadgesTab = BadgesTab

function BadgesTab:init(outer: any)
	Group.init(self)
	self.outer = outer

	self._camera = outer._camera

	local badges
	if J.Badges.filterReplacedBadges(false):size() <= 8 then
		badges = Class.make(J.BadgesList, false)
	else
		badges = Class.make(J.BadgesGrid, false)
	end
	self:add(badges)
	badges:setSize(WIDTH, HEIGHT)
end

-- ---------------- ChallengesTab ----------------

local ChallengesTab = Class.new(P .. "ChallengesTab", Group)
WndRanking.ChallengesTab = ChallengesTab

function ChallengesTab:init(outer: any)
	Group.init(self)
	self.outer = outer

	local Messages, Challenges, IconButton, Icons = J.Messages, J.Challenges, J.IconButton, J.Icons

	self._camera = outer._camera

	local pos = 0

	for i = 0, Challenges.NAME_IDS.length - 1 do
		local challenge = Challenges.NAME_IDS[i]

		local cb = Class.make(J.CheckBox, Messages.titleCase(Messages.get(Challenges, challenge)))
		cb:checked(bit32.band(J.Dungeon.challenges, Challenges.MASKS[i]) ~= 0)
		cb.active = false

		if i > 0 then
			pos += 1
		end
		cb:setRect(0, pos, WIDTH - 16, 15)

		self:add(cb)

		local info = Class.make(IconButton, Icons.get(Icons.INFO))
		function info.onClick(btn: any)
			IconButton.onClick(btn)
			J.ShatteredPixelDungeon
				.scene()
				:add(Class.make(J.WndMessage, Messages.get(Challenges, challenge .. "_desc")))
		end
		info:setRect(cb:right(), pos, 16, 15)
		self:add(info)

		pos = cb:bottom()
	end
end

-- ---------------- ItemButton ----------------

local Button = J.Button
local ItemButton = Class.new(P .. "ItemButton", Button)
WndRanking.ItemButton = ItemButton

ItemButton.HEIGHT = 23

function ItemButton:init(outer: any, item: any)
	Button.init(self)
	self.outer = outer

	self.item = item

	self.slot:item(item)
	local bg = self.bg
	if item.cursed and item.cursedKnown then
		bg.ra = f32(0.3)
		bg.ga = f32(-0.15)
		bg.ba = f32(-0.15)
	elseif not item:isIdentified() then
		if (Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand)) and item.cursedKnown then
			bg.ba = f32(0.3)
			bg.ra = f32(-0.1)
		else
			bg.ra = f32(0.35)
			bg.ba = f32(0.35)
		end
	end
end

function ItemButton:createChildren()
	self.bg = Class.make(J.ColorBlock, 28, ItemButton.HEIGHT, 0x9953564D)
	self:add(self.bg)

	self.slot = Class.make(J.ItemSlot)
	self:add(self.slot)

	self.name = J.PixelScene.renderTextBlock(7)
	self:add(self.name)

	Button.createChildren(self)
end

function ItemButton:layout()
	local PixelScene = J.PixelScene
	self.bg.x = self.x
	self.bg.y = self.y

	local slot, name = self.slot, self.name
	slot:setRect(self.x, self.y, 28, ItemButton.HEIGHT)
	PixelScene.align(slot)

	name:maxWidth(Jm.toInt(f32(self._width - slot:width() - 2)))
	name:text(J.Messages.titleCase(self.item:name()))
	name:setPos(f32(slot:right() + 2), f32(self.y + f32(f32(self._height - name:height()) / 2)))
	PixelScene.align(name)

	Button.layout(self)
end

function ItemButton:onPointerDown()
	self.bg:brightness(f32(1.5))
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, 0.7, 0.7, 1.2)
end

function ItemButton:onPointerUp()
	self.bg:brightness(1.0)
end

function ItemButton:onClick()
	J.Game.scene():add(Class.make(J.WndInfoItem, self.item))
end

-- ---------------- QuickSlotButton ----------------

local ItemSlot = J.ItemSlot
local QuickSlotButton = Class.new(P .. "QuickSlotButton", ItemSlot)
WndRanking.QuickSlotButton = QuickSlotButton

function QuickSlotButton:init(outer: any, item: any)
	ItemSlot.init(self, item)
	self.outer = outer
	self._item = item

	local bg = self.bg
	if item.cursed and item.cursedKnown then
		bg.ra = f32(0.2)
		bg.ga = f32(-0.1)
	elseif not item:isIdentified() then
		bg.ra = f32(0.1)
		bg.ba = f32(0.1)
	end
end

function QuickSlotButton:createChildren()
	self.bg = Class.make(J.ColorBlock, 1, 1, 0x9953564D)
	self:add(self.bg)

	ItemSlot.createChildren(self)
end

function QuickSlotButton:layout()
	self.bg.x = self.x
	self.bg.y = self.y
	self.bg:size(self:width(), self:height())

	ItemSlot.layout(self)
end

function QuickSlotButton:onPointerDown()
	self.bg:brightness(f32(1.5))
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, 0.7, 0.7, 1.2)
end

function QuickSlotButton:onPointerUp()
	self.bg:brightness(1.0)
end

function QuickSlotButton:onClick()
	J.Game.scene():add(Class.make(J.WndInfoItem, self._item))
end

return WndRanking
