-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndStory.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `WndStory(String text)` and `(Image icon, String title, String text)` are one init, told apart
-- by the argument count. The anonymous blocker is a PointerArea with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Window = J.Window
local WndStory = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndStory", Window)

local WIDTH_P = 125
local WIDTH_L = 180
local MARGIN = 2

function WndStory:init(...: any)
	local icon, title, text
	if select("#", ...) == 1 then
		text = ...
	else
		icon, title, text = ...
	end

	local Chrome, PixelScene = J.Chrome, J.PixelScene
	Window.init(self, 0, 0, Chrome.get(Chrome.Type.SCROLL))
	self.ttl = nil
	self.appearDelay = 0
	self.disappearDelay = 0

	local width = if PixelScene.landscape() then WIDTH_L - MARGIN * 2 else WIDTH_P - MARGIN * 2

	local y = MARGIN
	if icon ~= nil and title ~= nil then
		self.ttl = Class.make(J.IconTitle, icon, title)
		self.ttl:setRect(MARGIN, y, width - 2 * MARGIN, 0)
		y = self.ttl:bottom() + MARGIN
		self:add(self.ttl)
		self.ttl.tfLabel:invert()
	end

	self.tf = PixelScene.renderTextBlock(text, 6)
	self.tf:maxWidth(width)
	self.tf:invert()
	self.tf:setPos(MARGIN, y)
	self:add(self.tf)

	local wnd = self
	local blocker = Class.make(J.PointerArea, 0, 0, PixelScene.uiCamera.width, PixelScene.uiCamera.height)
	function blocker.onClick(_area: any, _event: any)
		wnd:onBackPressed()
	end
	blocker._camera = PixelScene.uiCamera
	self:add(blocker)

	self:resize(width + 2 * MARGIN, Jm.toInt(self.tf:bottom() + MARGIN))
end

function WndStory:setDelays(appearDelay: number, disappearDelay: number): any
	self.appearDelay = appearDelay
	if appearDelay > 0 then
		self.tf.visible = false
		self.chrome.visible = false
		self.shadow.visible = false
		if self.ttl ~= nil then
			self.ttl.visible = false
		end
	end

	self.disappearDelay = disappearDelay
	return self
end

function WndStory:onBackPressed()
	if self.appearDelay <= 0 and self.disappearDelay <= 0 then
		Window.onBackPressed(self)
	end
end

function WndStory:update()
	Window.update(self)

	local Game = J.Game
	if self.appearDelay > 0 then
		self.appearDelay = Jm.f32(self.appearDelay - Game.elapsed)
		if self.appearDelay <= 0 then
			self.tf.visible = true
			self.chrome.visible = true
			self.shadow.visible = true
			if self.ttl ~= nil then
				self.ttl.visible = true
			end
		end
	elseif self.disappearDelay > 0 then
		self.disappearDelay = Jm.f32(self.disappearDelay - Game.elapsed)
	end
end

return WndStory
