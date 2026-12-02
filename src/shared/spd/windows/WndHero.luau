-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndHero.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The inner classes StatsTab, TalentsTab, BuffsTab and BuffsTab.BuffSlot are WndHero.StatsTab,
-- WndHero.TalentsTab, WndHero.BuffsTab and WndHero.BuffSlot; none of them reads its window. The
-- three anonymous IconTabs are IconTabs with select assigned, the info IconButton one with onClick
-- and hoverText, the buff list a ScrollPane with onClick. StatsTab's private `statSlot(String,
-- String)` and `statSlot(String, int)` are one method. Hero's field STR is `_STR`. Layout
-- arithmetic is in Jm.f32, as Java's floats decide where PixelScene.align rounds.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local WndTabbed = J.WndTabbed
local WndHero = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHero", WndTabbed)
WndHero.__publicNoArgInit = true

local WIDTH = 120
local HEIGHT = 120

WndHero.lastIdx = 0

local StatsTab, TalentsTab, BuffsTab, BuffSlot

function WndHero:init()
	WndTabbed.init(self)

	local Icons = J.Icons
	local IconTab = WndTabbed.IconTab

	self:resize(WIDTH, HEIGHT)

	local stats = Class.make(StatsTab)
	self.stats = stats
	self:add(stats)

	local talents = Class.make(TalentsTab)
	self.talents = talents
	self:add(talents)
	talents:setRect(0, 0, WIDTH, HEIGHT)

	local buffs = Class.make(BuffsTab)
	self.buffs = buffs
	self:add(buffs)
	buffs:setRect(0, 0, WIDTH, HEIGHT)
	buffs:setupList()

	local tab = Class.make(IconTab, self, Icons.get(Icons.RANKINGS))
	tab.select = function(t: any, value: boolean)
		IconTab.select(t, value)
		if t.selected then
			WndHero.lastIdx = 0
			if not stats.visible then
				stats:initialize()
			end
		end
		stats.visible = t.selected
		stats.active = t.selected
	end
	self:add(tab)

	tab = Class.make(IconTab, self, Icons.get(Icons.TALENT))
	tab.select = function(t: any, value: boolean)
		IconTab.select(t, value)
		if t.selected then
			WndHero.lastIdx = 1
		end
		if t.selected then
			J.StatusPane.talentBlink = 0
		end
		talents.visible = t.selected
		talents.active = t.selected
	end
	self:add(tab)

	tab = Class.make(IconTab, self, Icons.get(Icons.BUFFS))
	tab.select = function(t: any, value: boolean)
		IconTab.select(t, value)
		if t.selected then
			WndHero.lastIdx = 2
		end
		buffs.visible = t.selected
		buffs.active = t.selected
	end
	self:add(tab)

	self:layoutTabs()

	talents:setRect(0, 0, WIDTH, HEIGHT)
	talents.pane:scrollTo(0, f32(talents.pane:content():height() - talents.pane:height()))
	talents:layout()

	self:select(WndHero.lastIdx)
end

function WndHero:onSignal(event: any): boolean
	local KeyBindings, SPDAction = J.KeyBindings, J.SPDAction
	if event.pressed and KeyBindings.getActionForKey(event) == SPDAction.HERO_INFO then
		self:onBackPressed()
		return true
	else
		return WndTabbed.onSignal(self, event)
	end
end

-- offset(int, int); Window's offset(Point) hands on to it
function WndHero:offset(xOffset: any, yOffset: number?)
	if yOffset == nil then
		WndTabbed.offset(self, xOffset)
		return
	end
	WndTabbed.offset(self, xOffset, yOffset)
	self.talents:layout()
	self.buffs:layout()
end

-- ---------------- StatsTab ----------------

StatsTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHero$StatsTab", J.Group)
WndHero.StatsTab = StatsTab

local STATS_GAP = 6

function StatsTab:init()
	J.Group.init(self)
	self.pos = 0
	self:initialize()
end

function StatsTab:initialize()
	local Dungeon, Messages, Window, Icons = J.Dungeon, J.Messages, J.Window, J.Icons
	local Statistics, ShatteredPixelDungeon = J.Statistics, J.ShatteredPixelDungeon

	for i = 1, self.length do
		local g = self.members._a[i]
		if g ~= nil then
			g:destroy()
		end
	end
	self:clear()

	local hero = Dungeon.hero

	local title = Class.make(J.IconTitle)
	title:icon(J.HeroSprite.avatar(hero))
	if hero:name() == hero:className() then
		title:label(string.upper(Messages.get(self, "title", hero.lvl, hero:className())))
	else
		title:label(string.upper(hero:name() .. "\n" .. Messages.get(self, "title", hero.lvl, hero:className())))
	end
	title:color(Window.TITLE_COLOR)
	title:setRect(0, 0, WIDTH - 16, 0)
	self:add(title)

	local IconButton = J.IconButton
	local infoButton = Class.make(IconButton, Icons.get(Icons.INFO))
	function infoButton.onClick(btn: any)
		IconButton.onClick(btn)
		if Class.isA(ShatteredPixelDungeon.scene(), J.GameScene) then
			J.GameScene.show(Class.make(J.WndHeroInfo, hero.heroClass))
		else
			ShatteredPixelDungeon.scene():addToFront(Class.make(J.WndHeroInfo, hero.heroClass))
		end
	end
	function infoButton.hoverText(_btn: any): string?
		return Messages.titleCase(Messages.get(J.WndKeyBindings, "hero_info"))
	end
	infoButton:setRect(title:right(), 0, 16, 16)
	self:add(infoButton)

	self.pos = f32(title:bottom() + 2 * STATS_GAP)

	local strBonus = hero:STR() - hero._STR
	if strBonus > 0 then
		self:statSlot(Messages.get(self, "str"), hero._STR .. " + " .. strBonus)
	elseif strBonus < 0 then
		self:statSlot(Messages.get(self, "str"), hero._STR .. " - " .. -strBonus)
	else
		self:statSlot(Messages.get(self, "str"), hero:STR())
	end
	if hero:shielding() > 0 then
		self:statSlot(Messages.get(self, "health"), hero.HP .. "+" .. hero:shielding() .. "/" .. hero.HT)
	else
		self:statSlot(Messages.get(self, "health"), hero.HP .. "/" .. hero.HT)
	end
	self:statSlot(Messages.get(self, "exp"), hero.exp .. "/" .. hero:maxExp())

	self.pos = f32(self.pos + STATS_GAP)

	self:statSlot(Messages.get(self, "gold"), Statistics.goldCollected)
	self:statSlot(Messages.get(self, "depth"), Statistics.deepestFloor)
	if Dungeon.daily then
		if not Dungeon.dailyReplay then
			self:statSlot(Messages.get(self, "daily_for"), "_" .. Dungeon.customSeedText .. "_")
		else
			self:statSlot(Messages.get(self, "replay_for"), "_" .. Dungeon.customSeedText .. "_")
		end
	elseif Dungeon.customSeedText ~= "" then
		self:statSlot(Messages.get(self, "custom_seed"), "_" .. Dungeon.customSeedText .. "_")
	else
		self:statSlot(Messages.get(self, "dungeon_seed"), J.DungeonSeed.convertToCode(Dungeon.seed))
	end

	self.pos = f32(self.pos + STATS_GAP)
end

-- statSlot(String label, String value) and statSlot(String label, int value)
function StatsTab:statSlot(label: string, value: any)
	if type(value) == "number" then
		value = tostring(Jm.toInt(value))
	end
	local PixelScene = J.PixelScene

	local size = 8
	local txt
	repeat
		txt = PixelScene.renderTextBlock(label, size)
		size -= 1
	until not (txt:width() >= f32(WIDTH * f32(0.55)))
	txt:setPos(0, f32(self.pos + f32(6 - txt:height()) / 2))
	PixelScene.align(txt)
	self:add(txt)

	size = 8
	repeat
		txt = PixelScene.renderTextBlock(value, size)
		size -= 1
	until not (txt:width() >= f32(WIDTH * f32(0.45)))
	txt:setPos(f32(WIDTH * f32(0.55)), f32(self.pos + f32(6 - txt:height()) / 2))
	PixelScene.align(txt)
	self:add(txt)

	self.pos = f32(self.pos + f32(STATS_GAP + txt:height()))
end

function StatsTab:height(): number
	return self.pos
end

-- ---------------- TalentsTab ----------------

TalentsTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHero$TalentsTab", J.Component)
WndHero.TalentsTab = TalentsTab

function TalentsTab:createChildren()
	J.Component.createChildren(self)
	self.pane = Class.make(J.TalentsPane, J.TalentButton.Mode.UPGRADE)
	self:add(self.pane)
end

function TalentsTab:layout()
	J.Component.layout(self)
	self.pane:setRect(self.x, self.y, self._width, self._height)
end

-- ---------------- BuffsTab ----------------

BuffsTab = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHero$BuffsTab", J.Component)
WndHero.BuffsTab = BuffsTab

local BUFFS_GAP = 2

function BuffsTab:init()
	J.Component.init(self)
	self.pos = 0
	self.slots = Class.make(J.ArrayList)
end

function BuffsTab:createChildren()
	J.Component.createChildren(self)

	local tab = self
	local buffList = Class.make(J.ScrollPane, Class.make(J.Component))
	function buffList.onClick(_pane: any, x: number, y: number)
		local size = tab.slots:size()
		for i = 0, size - 1 do
			if tab.slots:get(i):onClick(x, y) then
				break
			end
		end
	end
	self.buffList = buffList
	self:add(buffList)
end

function BuffsTab:layout()
	J.Component.layout(self)
	self.buffList:setRect(0, 0, self._width, self._height)
end

function BuffsTab:setupList()
	local BuffIndicator = J.BuffIndicator
	local content = self.buffList:content()
	for _, buff in J.Dungeon.hero:buffs() do
		if buff:icon() ~= BuffIndicator.NONE then
			local slot = Class.make(BuffSlot, buff)
			slot:setRect(0, self.pos, WIDTH, slot.icon:height())
			content:add(slot)
			self.slots:add(slot)
			self.pos = f32(self.pos + f32(BUFFS_GAP + slot:height()))
		end
	end
	content:setSize(self.buffList:width(), self.pos)
	self.buffList:setSize(self.buffList:width(), self.buffList:height())
end

-- ---------------- BuffsTab.BuffSlot ----------------

BuffSlot = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHero$BuffsTab$BuffSlot", J.Component)
WndHero.BuffSlot = BuffSlot

function BuffSlot:init(buff: any)
	J.Component.init(self)
	local PixelScene = J.PixelScene
	self.buff = buff

	local icon = Class.make(J.BuffIcon, buff, true)
	self.icon = icon
	icon.y = self.y
	self:add(icon)

	local txt = PixelScene.renderTextBlock(J.Messages.titleCase(buff:name()), 8)
	self.txt = txt
	txt:setPos(f32(icon._width + BUFFS_GAP), f32(self.y + f32(icon._height - txt:height()) / 2))
	PixelScene.align(txt)
	self:add(txt)
end

function BuffSlot:layout()
	J.Component.layout(self)
	local icon, txt = self.icon, self.txt
	icon.y = self.y
	txt:maxWidth(Jm.toInt(self._width - icon:width()))
	txt:setPos(f32(icon._width + BUFFS_GAP), f32(self.y + f32(icon._height - txt:height()) / 2))
	J.PixelScene.align(txt)
end

function BuffSlot:onClick(x: number, y: number): boolean
	if self:inside(x, y) then
		J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
		J.GameScene.show(Class.make(J.WndInfoBuff, self.buff))
		return true
	else
		return false
	end
end

return WndHero
