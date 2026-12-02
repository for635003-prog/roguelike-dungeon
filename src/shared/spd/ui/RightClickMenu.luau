-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/RightClickMenu.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructors RightClickMenu(Item) and RightClickMenu(Image icon, String title, String...
-- options) are one init, told apart by the first argument (an Image). The blocker, the journal
-- button and the option buttons are anonymous subclasses with their overrides on them
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component
local RightClickMenu = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.RightClickMenu", Component)

function RightClickMenu:init(a: any, title: string?, ...: any)
	Component.init(self)
	self.item = nil
	self.childOffset = nil

	if Class.isA(a, J.Image) then
		-- the varargs given one by one or as one String[]
		local first = ...
		local options = if select("#", ...) == 1 and J.JArray.isArray(first) then first else J.JArray.of(...)
		self:setup(a, title :: string, options)
		return
	end

	local item = a
	local Dungeon, Messages = J.Dungeon, J.Messages
	local actions = item:actions(Dungeon.hero)
	if actions:remove(item:defaultAction()) then
		actions:add(0, item:defaultAction())
	end
	local options = actions:toArray()

	self.item = item

	self:setup(Class.make(J.ItemSprite, item), Messages.titleCase(item:name()), options)
end

function RightClickMenu:setup(icon: any, title: string, options: any)
	local Chrome, PixelScene, Window, Dungeon = J.Chrome, J.PixelScene, J.Window, J.Dungeon
	local menu = self

	self.bg = Chrome.get(Chrome.Type.TOAST_TR_HEAVY)
	self:add(self.bg)

	self.icon = icon
	self:add(icon)

	self.titleText = PixelScene.renderTextBlock(title, 6)
	self.titleText:maxWidth(50)
	self.titleText:hardlight(Window.TITLE_COLOR)
	self:add(self.titleText)

	self.separator = Class.make(J.ColorBlock, 1, 1, 0xFF000000)
	self:add(self.separator)

	local blocker = Class.make(J.PointerArea, 0, 0, 0, 0)
	function blocker.onSignal(area: any, event: any): boolean
		local Jm = J.Jm
		local hit = event ~= nil
			and area.target:overlapsScreenPoint(Jm.toInt(event.current.x), Jm.toInt(event.current.y))
		if event ~= nil and event.type == J.PointerEvent.Type.HOVER and not hit then
			menu:destroy()
			menu:killAndErase()
		elseif hit then
			return true
		end
		return false
	end
	self.blocker = blocker
	blocker.target = self.bg
	self:add(blocker)

	local item = self.item
	if item ~= nil and Dungeon.hero.belongings:contains(item) then
		local ItemJournalButton = J.ItemJournalButton
		self.topRightButton = Class.makeWith(ItemJournalButton, {
			onClick = function(button: any)
				menu:destroy()
				menu:killAndErase()
				J.GameScene.centerNextWndOnInvPane()
				ItemJournalButton.onClick(button)
			end,
		}, item, nil)
		self.topRightButton:setSize(16, 16)
		self:add(self.topRightButton)
	end

	local RedButton = J.RedButton
	self.buttons = J.JArray.new(options.length, nil)
	for i = 0, options.length - 1 do
		local finalI = i
		self.buttons[i] = Class.makeWith(RedButton, {
			onClick = function(button: any)
				RedButton.onClick(button)
				if menu.childOffset ~= nil then
					J.GameScene.nextWndOffset(menu.childOffset)
				end
				if item ~= nil then
					item:execute(Dungeon.hero, options[finalI])

					if options[finalI] == item:defaultAction() and item.usesTargeting then
						J.InventoryPane.useTargeting()
					end
				end
				menu:onSelect(finalI)
				menu:destroy()
				menu:killAndErase()
			end,
		}, options[finalI], 6)
		if item ~= nil then
			if options[i] == item:defaultAction() then
				self.buttons[i]:textColor(Window.TITLE_COLOR)
			end
			self.buttons[i]:text(item:actionName(options[i], Dungeon.hero))
		end
		self:add(self.buttons[i])
	end
end

function RightClickMenu:setChildWindowOffset(offset: any)
	self.childOffset = offset
end

function RightClickMenu:onSelect(_index: number) end

function RightClickMenu:layout()
	Component.layout(self)

	local bg, icon, titleText, separator = self.bg, self.icon, self.titleText, self.separator
	local topRightButton, buttons = self.topRightButton, self.buttons

	local topHeight = math.max(icon:height(), titleText:height())
	if topRightButton ~= nil then
		topHeight = math.max(topHeight, topRightButton:height())
	end

	self._height = 0
	self._height += bg:marginVer()
	self._height += topHeight
	self._height += 2
	self._height += 13 * buttons.length

	self._width = icon:width() + 2 + titleText:width() + bg:marginVer()
	if topRightButton ~= nil then
		self._width += 2 + topRightButton:width()
	end

	for _, button in buttons do
		if self._width < button:reqWidth() + bg:marginHor() then
			self._width = button:reqWidth() + bg:marginHor()
		end
	end

	local camera = self._camera
	if self.x + self._width > (camera.width + camera.scroll.x) then
		self.x -= (self.x + self._width - (camera.width + camera.scroll.x))
	end
	if self.y + self._height > (camera.height + camera.scroll.y) then
		self.y -= (self.y + self._height - (camera.height + camera.scroll.y))
	end

	local x, y = self.x, self.y
	bg.x = x
	bg.y = y

	icon.x = x + bg:marginLeft()
	icon.y = y + bg:marginTop() + (topHeight - icon:height()) / 2

	titleText:setPos(icon.x + icon:width() + 2, y + bg:marginTop() + (topHeight - titleText:height()) / 2)

	if topRightButton ~= nil then
		topRightButton:setPos(titleText:right() + 2, y + bg:marginTop() + (topHeight - topRightButton:height()) / 2)
	end

	separator.x = x + bg:marginLeft()
	separator.y = y + bg:marginTop() + topHeight + 1
	separator:size(self._width - bg:marginHor(), 1)

	local top = separator.y + 2
	for _, button in buttons do
		button:setRect(x + bg:marginLeft(), top, self._width - bg:marginHor(), 12)
		top = button:bottom() + 1
	end

	bg:size(self._width, self._height)
end

return RightClickMenu
