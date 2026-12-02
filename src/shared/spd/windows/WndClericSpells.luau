-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndClericSpells.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- SpellButton is a non-static inner class (Class.inner): its window is the first argument, as
-- WndBag's tabs hold theirs. The anonymous IconButton of the info button and the anonymous
-- RightClickMenu are instances with onClick / onSelect assigned. GameScene.uiCamera is PixelScene's
-- static. Layout arithmetic is Java's int arithmetic.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndClericSpells = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndClericSpells", Window)

WndClericSpells.WIDTH = 120
WndClericSpells.BTN_SIZE = 20

local IconButton = J.IconButton
local SpellButton =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndClericSpells$SpellButton", IconButton))
WndClericSpells.SpellButton = SpellButton

function WndClericSpells:init(tome: any, cleric: any, info: boolean)
	Window.init(self)

	local Messages = J.Messages
	local PixelScene = J.PixelScene
	local Icons = J.Icons
	local WIDTH = WndClericSpells.WIDTH
	local BTN_SIZE = WndClericSpells.BTN_SIZE
	local wnd = self

	local title
	if not info then
		title = Class.make(
			J.IconTitle,
			Class.make(J.ItemSprite, tome),
			Messages.titleCase(Messages.get(self, "cast_title"))
		)
	else
		title = Class.make(J.IconTitle, Icons.get(Icons.INFO), Messages.titleCase(Messages.get(self, "info_title")))
	end
	title:setRect(0, 0, WIDTH, 0)
	self:add(title)

	local btnInfo = Class.make(IconButton, if info then Class.make(J.ItemSprite, tome) else Icons.get(Icons.INFO))
	function btnInfo.onClick(_b: any)
		J.GameScene.show(Class.make(WndClericSpells, tome, cleric, not info))
		wnd:hide()
	end
	btnInfo:setRect(WIDTH - 16, 0, 16, 16)
	self:add(btnInfo)

	local msg
	if info then
		msg = PixelScene.renderTextBlock(Messages.get(self, "info_desc"), 6)
	elseif J.DeviceCompat.isDesktop() then
		msg = PixelScene.renderTextBlock(Messages.get(self, "cast_desc_desktop"), 6)
	else
		msg = PixelScene.renderTextBlock(Messages.get(self, "cast_desc_mobile"), 6)
	end
	msg:maxWidth(WIDTH)
	msg:setPos(0, title:bottom() + 4)
	self:add(msg)

	local top = Jm.toInt(msg:bottom()) + 4

	for i = 1, J.Talent.MAX_TALENT_TIERS do
		local spells = J.ClericSpell.getSpellList(cleric, i)

		if not spells:isEmpty() and i ~= 1 then
			top += BTN_SIZE + 2
			local sep = Class.make(J.ColorBlock, WIDTH, 1, 0xFF000000)
			sep.y = top
			self:add(sep)
			top += 3
		end

		local spellBtns = Class.make(J.ArrayList)
		for _, spell in spells do
			local spellBtn = Class.make(SpellButton, self, spell, tome, info)
			self:add(spellBtn)
			spellBtns:add(spellBtn)
		end

		local left = 2 + Jm.idiv(WIDTH - spellBtns:size() * (BTN_SIZE + 4), 2)
		for _, btn in spellBtns do
			btn:setRect(left, top, BTN_SIZE, BTN_SIZE)
			left = Jm.toInt(left + btn:width() + 4)
		end
	end

	self:resize(WIDTH, top + BTN_SIZE)

	--if we are on mobile, offset the window down to just above the toolbar
	if J.SPDSettings.interfaceSize() ~= 2 then
		self:offset(0, Jm.toInt(Jm.idiv(PixelScene.uiCamera.height, 2) - 30 - Jm.idiv(self.height, 2)))
	end
end

-- ---------- SpellButton ----------

-- the window's cast: what onClick and the menu's first option do
local function cast(btn: any)
	local Dungeon = J.Dungeon
	btn.wnd:hide()
	if not btn.tome:canCast(Dungeon.hero, btn.spell) then
		J.GLog.w(J.Messages.get(J.HolyTome, "no_spell"))
	else
		btn.spell:onCast(btn.tome, Dungeon.hero)

		if btn.spell:targetingFlags() ~= -1 and Dungeon.quickslot:contains(btn.tome) then
			btn.tome.targetingSpell = btn.spell
			J.QuickSlotButton.useTargeting(Dungeon.quickslot:getSlot(btn.tome))
		end
	end
end

local function showInfo(btn: any)
	local Messages = J.Messages
	J.GameScene.show(
		Class.make(
			J.WndTitledMessage,
			Class.make(J.HeroIcon, btn.spell),
			Messages.titleCase(btn.spell:name()),
			btn.spell:desc()
		)
	)
end

function SpellButton:init(wnd: any, spell: any, tome: any, info: boolean)
	self.wnd = wnd
	self.bg = nil
	IconButton.init(self, Class.make(J.HeroIcon, spell))

	self.spell = spell
	self.tome = tome
	self.info = info

	local Dungeon = J.Dungeon
	if not tome:canCast(Dungeon.hero, spell) then
		self._icon:alpha(0.3)
	elseif spell == J.GuidingLight.INSTANCE and spell:chargeUse(Dungeon.hero) == 0 then
		self._icon:brightness(3)
	end

	local Chrome = J.Chrome
	self.bg = Chrome.get(Chrome.Type.TOAST)
	self:addToBack(self.bg)
end

function SpellButton:onPointerDown()
	IconButton.onPointerDown(self)
	if self.spell == J.GuidingLight.INSTANCE and self.spell:chargeUse(J.Dungeon.hero) == 0 then
		self._icon:brightness(4)
	end
end

function SpellButton:onPointerUp()
	IconButton.onPointerUp(self)
	local Dungeon = J.Dungeon
	if not self.tome:canCast(Dungeon.hero, self.spell) then
		self._icon:alpha(0.3)
	elseif self.spell == J.GuidingLight.INSTANCE and self.spell:chargeUse(Dungeon.hero) == 0 then
		self._icon:brightness(3)
	end
end

function SpellButton:layout()
	IconButton.layout(self)
	if self.bg ~= nil then
		self.bg:size(self._width, self._height)
		self.bg.x = self.x
		self.bg.y = self.y
	end
end

function SpellButton:onClick()
	if self.info then
		showInfo(self)
	else
		cast(self)
	end
end

function SpellButton:onLongClick(): boolean
	self.wnd:hide()
	self.tome:setQuickSpell(self.spell)
	return true
end

function SpellButton:onRightClick()
	IconButton.onRightClick(self)
	local Messages = J.Messages
	local r = Class.make(
		J.RightClickMenu,
		Class.make(J.Image, self._icon),
		Messages.titleCase(self.spell:name()),
		Messages.get(WndClericSpells, "cast"),
		Messages.get(WndClericSpells, "info"),
		Messages.get(WndClericSpells, "quick_cast")
	)
	local btn = self
	function r.onSelect(_menu: any, index: number)
		if index == 0 then
			cast(btn)
		elseif index == 1 then
			showInfo(btn)
		elseif index == 2 then
			btn.wnd:hide()
			btn.tome:setQuickSpell(btn.spell)
		end
		--default: do nothing
	end
	self.parent:addToFront(r)
	r._camera = self:camera()
	local mousePos = J.PointerEvent.currentHoverPos()
	mousePos = self:camera():screenToCamera(Jm.toInt(mousePos.x), Jm.toInt(mousePos.y))
	r:setPos(mousePos.x - 3, mousePos.y - 3)
end

function SpellButton:hoverText(): string?
	return "_" .. J.Messages.titleCase(self.spell:name()) .. "_\n" .. self.spell:shortDesc()
end

return WndClericSpells
