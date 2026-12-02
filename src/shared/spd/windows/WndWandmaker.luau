-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndWandmaker.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private inner RewardWindow reads its window: `WndWandmaker.RewardWindow`, made with the
-- window first, as WndSadGhost's. The anonymous ItemButtons and RedButtons are objects of their
-- classes with onClick assigned. `(WIDTH - BTN_GAP) / 2` is an int division.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndWandmaker = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndWandmaker", Window)

local WIDTH = 120
local BTN_SIZE = 32
local BTN_GAP = 5
local GAP = 2

function WndWandmaker:init(wandmaker: any, item: any)
	Window.init(self)

	local PixelScene, Messages, ItemButton = J.PixelScene, J.Messages, J.ItemButton
	local Wandmaker = J.Wandmaker
	local wnd = self

	self.wandmaker = wandmaker
	self.questItem = item

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(Class.make(J.ItemSprite, item:image(), nil))
	titlebar:label(Messages.titleCase(item:name()))
	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	local msg = ""
	if Class.isA(item, J.CorpseDust) then
		msg = Messages.get(self, "dust")
	elseif Class.isA(item, J.Embers) then
		msg = Messages.get(self, "ember")
	elseif Class.isA(item, J.Rotberry.Seed) then
		msg = Messages.get(self, "berry")
	end

	local message = PixelScene.renderTextBlock(msg, 6)
	message:maxWidth(WIDTH)
	message:setPos(0, titlebar:bottom() + GAP)
	self:add(message)

	local btnWand1 = Class.make(ItemButton)
	function btnWand1.onClick(btn: any)
		if J.Dungeon.hero.belongings:contains(wnd.questItem) and btn:item() ~= nil then
			J.GameScene.show(Class.make(WndWandmaker.RewardWindow, wnd, btn:item()))
		else
			wnd:hide()
		end
	end
	btnWand1:item(Wandmaker.Quest.wand1)
	btnWand1:setRect(
		(WIDTH - BTN_GAP) // 2 - BTN_SIZE,
		f32(f32(message:top() + message:height()) + BTN_GAP),
		BTN_SIZE,
		BTN_SIZE
	)
	self:add(btnWand1)

	local btnWand2 = Class.make(ItemButton)
	function btnWand2.onClick(btn: any)
		if J.Dungeon.hero.belongings:contains(wnd.questItem) and btn:item() ~= nil then
			J.GameScene.show(Class.make(WndWandmaker.RewardWindow, wnd, btn:item()))
		else
			wnd:hide()
		end
	end
	btnWand2:item(Wandmaker.Quest.wand2)
	btnWand2:setRect(f32(btnWand1:right() + BTN_GAP), btnWand1:top(), BTN_SIZE, BTN_SIZE)
	self:add(btnWand2)

	self:resize(WIDTH, Jm.toInt(f32(btnWand2:bottom())))
end

function WndWandmaker:selectReward(reward: any)
	local Dungeon, Messages = J.Dungeon, J.Messages

	if reward == nil then
		return
	end

	self:hide()

	self.questItem:detach(Dungeon.hero.belongings.backpack)

	reward:identify(false)
	if reward:doPickUp(Dungeon.hero) then
		J.GLog.i(Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", reward:name())))
	else
		Dungeon.level:drop(reward, self.wandmaker.pos).sprite:drop()
	end

	self.wandmaker:yell(Messages.get(self, "farewell", Messages.titleCase(Dungeon.hero:name())))
	self.wandmaker:destroy()

	self.wandmaker.sprite:die()

	J.Wandmaker.Quest.complete()
end

-- ---------------- RewardWindow ----------------

local WndInfoItem = J.WndInfoItem
local RewardWindow =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndWandmaker$RewardWindow", WndInfoItem)
WndWandmaker.RewardWindow = RewardWindow

function RewardWindow:init(outer: any, item: any)
	WndInfoItem.init(self, item)
	self.outer = outer

	local Messages, RedButton = J.Messages, J.RedButton
	local rw = self

	local btnConfirm = Class.make(RedButton, Messages.get(J.WndSadGhost, "confirm"))
	function btnConfirm.onClick(_btn: any)
		rw:hide()
		outer:selectReward(item)
	end
	btnConfirm:setRect(0, self.height + 2, self.width // 2 - 1, 16)
	self:add(btnConfirm)

	local btnCancel = Class.make(RedButton, Messages.get(J.WndSadGhost, "cancel"))
	function btnCancel.onClick(_btn: any)
		rw:hide()
	end
	btnCancel:setRect(f32(btnConfirm:right() + 2), self.height + 2, btnConfirm:width(), 16)
	self:add(btnCancel)

	self:resize(self.width, Jm.toInt(f32(btnCancel:bottom())))
end

return WndWandmaker
