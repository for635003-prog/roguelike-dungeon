-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndSadGhost.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private inner RewardWindow reads its window: it is `WndSadGhost.RewardWindow`, whose
-- constructor takes the window first (`Class.make(WndSadGhost.RewardWindow, wnd, item)`), as
-- WndTabbed's tabs (docs/PORTING.md section 9). The anonymous ItemButtons and RedButtons are
-- objects of their classes with onClick assigned. `(WIDTH - BTN_GAP) / 2` is an int division.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndSadGhost = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSadGhost", Window)

local WIDTH = 120
local BTN_SIZE = 32
local BTN_GAP = 5
local GAP = 2

function WndSadGhost:init(ghost: any, type: number)
	Window.init(self)

	local PixelScene, Messages, ItemButton = J.PixelScene, J.Messages, J.ItemButton
	local Ghost = J.Ghost
	local wnd = self

	self.ghost = ghost

	local titlebar = Class.make(J.IconTitle)
	local message
	if type == 2 then
		titlebar:icon(Class.make(J.GnollTricksterSprite))
		titlebar:label(Messages.get(self, "gnoll_title"))
		message =
			PixelScene.renderTextBlock(Messages.get(self, "gnoll") .. "\n\n" .. Messages.get(self, "give_item"), 6)
	elseif type == 3 then
		titlebar:icon(Class.make(J.GreatCrabSprite))
		titlebar:label(Messages.get(self, "crab_title"))
		message = PixelScene.renderTextBlock(Messages.get(self, "crab") .. "\n\n" .. Messages.get(self, "give_item"), 6)
	else -- case 1: default:
		titlebar:icon(Class.make(J.FetidRatSprite))
		titlebar:label(Messages.get(self, "rat_title"))
		message = PixelScene.renderTextBlock(Messages.get(self, "rat") .. "\n\n" .. Messages.get(self, "give_item"), 6)
	end

	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	message:maxWidth(WIDTH)
	message:setPos(0, titlebar:bottom() + GAP)
	self:add(message)

	local btnWeapon = Class.make(ItemButton)
	function btnWeapon.onClick(btn: any)
		J.GameScene.show(Class.make(WndSadGhost.RewardWindow, wnd, btn:item()))
	end
	btnWeapon:item(Ghost.Quest.weapon)
	btnWeapon:setRect(
		(WIDTH - BTN_GAP) // 2 - BTN_SIZE,
		f32(f32(message:top() + message:height()) + BTN_GAP),
		BTN_SIZE,
		BTN_SIZE
	)
	self:add(btnWeapon)

	local btnArmor = Class.make(ItemButton)
	function btnArmor.onClick(btn: any)
		J.GameScene.show(Class.make(WndSadGhost.RewardWindow, wnd, btn:item()))
	end
	btnArmor:item(Ghost.Quest.armor)
	btnArmor:setRect(f32(btnWeapon:right() + BTN_GAP), btnWeapon:top(), BTN_SIZE, BTN_SIZE)
	self:add(btnArmor)

	self:resize(WIDTH, Jm.toInt(f32(btnArmor:bottom())) + BTN_GAP)
end

function WndSadGhost:selectReward(reward: any)
	local Dungeon, Messages, Ghost = J.Dungeon, J.Messages, J.Ghost
	self:hide()

	if reward == nil then
		return
	end

	if Class.isA(reward, J.Weapon) and Ghost.Quest.enchant ~= nil then
		reward:enchant(Ghost.Quest.enchant)
	elseif Class.isA(reward, J.Armor) and Ghost.Quest.glyph ~= nil then
		reward:inscribe(Ghost.Quest.glyph)
	end

	reward:identify(false)
	if reward:doPickUp(Dungeon.hero) then
		J.GLog.i(Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", reward:name())))
	else
		Dungeon.level:drop(reward, self.ghost.pos).sprite:drop()
	end

	self.ghost:yell(Messages.get(self, "farewell"))
	self.ghost:die(nil)

	Ghost.Quest.complete()
end

-- ---------------- RewardWindow ----------------

local WndInfoItem = J.WndInfoItem
local RewardWindow = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndSadGhost$RewardWindow", WndInfoItem)
WndSadGhost.RewardWindow = RewardWindow

function RewardWindow:init(outer: any, item: any)
	WndInfoItem.init(self, item)
	self.outer = outer

	local Messages, RedButton = J.Messages, J.RedButton
	local rw = self

	local btnConfirm = Class.make(RedButton, Messages.get(WndSadGhost, "confirm"))
	function btnConfirm.onClick(_btn: any)
		rw:hide()
		outer:selectReward(item)
	end
	btnConfirm:setRect(0, self.height + 2, self.width // 2 - 1, 16)
	self:add(btnConfirm)

	local btnCancel = Class.make(RedButton, Messages.get(WndSadGhost, "cancel"))
	function btnCancel.onClick(_btn: any)
		rw:hide()
	end
	btnCancel:setRect(f32(btnConfirm:right() + 2), self.height + 2, btnConfirm:width(), 16)
	self:add(btnCancel)

	self:resize(self.width, Jm.toInt(f32(btnCancel:bottom())))
end

return WndSadGhost
