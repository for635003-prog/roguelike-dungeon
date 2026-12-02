-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndResurrect.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `itemSelector` holds the anonymous WndBag.ItemSelector, made by its field initializer
-- (before the constructor's body, as Java runs it) with the methods assigned. The anonymous
-- ItemButtons, RedButton and WndOptions are objects of their classes with their overrides
-- assigned. `Icons.WARNING.get()` is `Icons.get(Icons.WARNING)`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndResurrect = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndResurrect", Window)

local WIDTH = 120
local BTN_HEIGHT = 20
local GAP = 2
local BTN_GAP = 10
local BTN_SIZE = 36

WndResurrect.instance = nil :: any

local makeItemSelector

function WndResurrect:init(ankh: any)
	Window.init(self)
	-- field initializer
	self.itemSelector = makeItemSelector(self)

	local PixelScene, Messages, Icons, ItemButton, RedButton =
		J.PixelScene, J.Messages, J.Icons, J.ItemButton, J.RedButton
	local Dungeon = J.Dungeon
	local wnd = self

	WndResurrect.instance = self

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(Class.make(J.ItemSprite, ankh:image(), nil))
	titlebar:label(Messages.titleCase(Messages.get(self, "title")))
	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	local message = PixelScene.renderTextBlock(Messages.get(self, "message"), 6)
	message:maxWidth(WIDTH)
	message:setPos(0, titlebar:bottom() + GAP)
	self:add(message)

	local btnItem1 = Class.make(ItemButton)
	function btnItem1.onClick(_btn: any)
		wnd.btnPressed = wnd.btnItem1
		J.GameScene.selectItem(wnd.itemSelector)
	end
	self.btnItem1 = btnItem1
	btnItem1:item(Dungeon.hero.belongings:weapon())
	btnItem1:setRect((WIDTH - BTN_GAP) / 2 - BTN_SIZE, f32(message:bottom() + BTN_GAP), BTN_SIZE, BTN_SIZE)
	self:add(btnItem1)

	local btnItem2 = Class.make(ItemButton)
	function btnItem2.onClick(_btn: any)
		wnd.btnPressed = wnd.btnItem2
		J.GameScene.selectItem(wnd.itemSelector)
	end
	self.btnItem2 = btnItem2
	btnItem2:item(Dungeon.hero.belongings:armor())
	btnItem2:setRect(f32(btnItem1:right() + BTN_GAP), btnItem1:top(), BTN_SIZE, BTN_SIZE)
	self:add(btnItem2)

	local btnContinue = Class.make(RedButton, Messages.get(self, "confirm"))
	function btnContinue.onClick(_btn: any)
		if wnd.btnItem1:item() == nil or wnd.btnItem2:item() == nil then
			local options = Class.make(
				J.WndOptions,
				Icons.get(Icons.WARNING),
				Messages.get(WndResurrect, "warn_title"),
				Messages.get(WndResurrect, "warn_body"),
				Messages.get(WndResurrect, "warn_yes"),
				Messages.get(WndResurrect, "warn_no")
			)
			function options.onSelect(_o: any, index: number)
				if index == 0 then
					wnd:resurrect(ankh)
				end
			end
			J.GameScene.show(options)
		else
			wnd:resurrect(ankh)
		end
	end
	self.btnContinue = btnContinue
	btnContinue:setRect(0, f32(btnItem1:bottom() + BTN_GAP), WIDTH, BTN_HEIGHT)
	self:add(btnContinue)

	self:resize(WIDTH, Jm.toInt(f32(btnContinue:bottom())))
end

function WndResurrect:resurrect(ankh: any)
	local Dungeon = J.Dungeon
	self:hide()

	J.Statistics.ankhsUsed += 1
	J.Catalog.countUse(J.Ankh)

	ankh:detach(Dungeon.hero.belongings.backpack)

	if self.btnItem1:item() ~= nil then
		self.btnItem1:item().keptThoughLostInvent = true
	end
	if self.btnItem2:item() ~= nil then
		self.btnItem2:item().keptThoughLostInvent = true
	end

	local InterlevelScene = J.InterlevelScene
	InterlevelScene.mode = InterlevelScene.Mode.RESURRECT
	J.Game.switchScene(InterlevelScene)
end

-- the anonymous WndBag.ItemSelector of the field `itemSelector`
makeItemSelector = function(wnd: any): any
	local s = Class.make(J.WndBag.ItemSelector)
	function s.textPrompt(_s: any): string
		return J.Messages.get(WndResurrect, "prompt")
	end
	function s.itemSelectable(_s: any, item: any): boolean
		--cannot select ankhs or bags or equippable items that aren't equipped
		return not (Class.isA(item, J.Ankh) or Class.isA(item, J.Bag))
	end
	function s.onSelect(_s: any, item: any)
		if item ~= nil and wnd.btnPressed.parent ~= nil then
			wnd.btnPressed:item(item)

			if wnd.btnItem1:item() == wnd.btnItem2:item() then
				if wnd.btnPressed == wnd.btnItem1 then
					wnd.btnItem2:clear()
				else
					wnd.btnItem1:clear()
				end
			end
		end
	end
	return s
end

function WndResurrect:destroy()
	Window.destroy(self)
	WndResurrect.instance = nil
end

function WndResurrect:onBackPressed() end

return WndResurrect
