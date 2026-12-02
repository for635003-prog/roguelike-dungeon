-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndImpOld.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous RedButton is a RedButton with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndImpOld = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndImpOld", Window)

local WIDTH = 120
local BTN_HEIGHT = 20
local GAP = 2

function WndImpOld:init(imp: any, tokens: any)
	Window.init(self)

	local PixelScene, Messages = J.PixelScene, J.Messages
	local wnd = self

	local titlebar = Class.make(J.IconTitle)
	titlebar:icon(Class.make(J.ItemSprite, tokens:image(), nil))
	titlebar:label(Messages.titleCase(tokens:name()))
	titlebar:setRect(0, 0, WIDTH, 0)
	self:add(titlebar)

	local message = PixelScene.renderTextBlock(Messages.get(self, "message"), 6)
	message:maxWidth(WIDTH)
	message:setPos(0, titlebar:bottom() + GAP)
	self:add(message)

	local btnReward = Class.make(J.RedButton, Messages.get(self, "reward"))
	function btnReward.onClick(_btn: any)
		wnd:takeReward(imp, tokens, J.Imp.Quest.reward)
	end
	btnReward:setRect(0, f32(f32(message:top() + message:height()) + GAP), WIDTH, BTN_HEIGHT)
	self:add(btnReward)

	self:resize(WIDTH, Jm.toInt(f32(btnReward:bottom())))
end

function WndImpOld:takeReward(imp: any, tokens: any, reward: any)
	local Dungeon, Messages = J.Dungeon, J.Messages

	self:hide()

	tokens:detachAll(Dungeon.hero.belongings.backpack)
	if reward == nil then
		return
	end

	reward:identify(false)
	if reward:doPickUp(Dungeon.hero) then
		J.GLog.i(Messages.capitalize(Messages.get(Dungeon.hero, "you_now_have", reward:name())))
	else
		Dungeon.level:drop(reward, imp.pos).sprite:drop()
	end

	imp:flee()

	J.Imp.Quest.oldComplete()
end

return WndImpOld
