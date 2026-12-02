-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndHardNotification.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- a notification window that the player can't get rid of quickly, good for forcibly telling a message
-- USE THIS SPARINGLY
--
-- `WndHardNotification(Image icon, String title, String message, String btnMessage, int time)` and
-- `(Component titlebar, String message, String btnMessage, int time)` are one init, told apart by
-- the argument count. The anonymous RedButton is a RedButton with onClick assigned. `timeLeft` is
-- a double in Java and a plain number here; `incTime` a float.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local WndTitledMessage = J.WndTitledMessage
local WndHardNotification =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndHardNotification", WndTitledMessage)

function WndHardNotification:init(...: any)
	local titlebar, message, btnMessage, time
	if select("#", ...) >= 5 then
		local icon, title
		icon, title, message, btnMessage, time = ...
		titlebar = Class.make(J.IconTitle, icon, title)
	else
		titlebar, message, btnMessage, time = ...
	end

	WndTitledMessage.init(self, titlebar, message)
	self.incTime = 0

	self.timeLeft = time
	self.btnMessage = btnMessage

	local wnd = self
	self.btnOkay = Class.make(J.RedButton, btnMessage .. " (" .. time .. ")")
	function self.btnOkay.onClick(_btn: any)
		wnd:buttonPressed()
		wnd:hide()
	end
	self.btnOkay:setRect(0, self.height + WndTitledMessage.GAP, self.width, 16)
	self.btnOkay:enable(false)
	self:add(self.btnOkay)

	self:resize(self.width, Jm.toInt(self.btnOkay:bottom()))
end

function WndHardNotification:update()
	WndTitledMessage.update(self)

	self.incTime = Jm.f32(self.incTime + J.Game.elapsed)
	if self.timeLeft <= 0 and not self.btnOkay.active then
		self.btnOkay:enable(true)
		self.btnOkay:text(self.btnMessage)
	elseif self.timeLeft > 0 and self.incTime >= 1 then
		self.timeLeft -= self.incTime
		self.incTime = 0
		self.btnOkay:text(self.btnMessage .. " (" .. Jm.toInt(math.ceil(self.timeLeft)) .. ")")
		self.btnOkay:enable(false)
	end
end

function WndHardNotification:buttonPressed()
	-- nothing by default
end

function WndHardNotification:onBackPressed()
	if self.timeLeft <= 0 then
		WndTitledMessage.onBackPressed(self)
	end
end

return WndHardNotification
