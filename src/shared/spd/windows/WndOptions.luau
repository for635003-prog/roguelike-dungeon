-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndOptions.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `new WndOptions(Image icon, String title, String message, String... options)` and
-- `new WndOptions(String title, String message, String... options)` are one init, told apart by
-- the first argument: a string (or nil, a null title) is the second form, anything else an icon.
-- The original's anonymous subclasses override enabled, hasInfo, hasIcon and getIcon, which the
-- constructor calls: make those with Class.makeWith(WndOptions, methods, ...), which puts the
-- methods on the object before its constructor runs; onSelect and onInfo may be assigned after.
-- Each option's anonymous RedButton and info IconButton is one with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndOptions = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndOptions", Window)

WndOptions.WIDTH_P = 120
WndOptions.WIDTH_L = 144

WndOptions.MARGIN = 2
WndOptions.BUTTON_HEIGHT = 18

function WndOptions:init(a: any, ...: any)
	Window.init(self)

	local PixelScene = J.PixelScene
	local MARGIN = WndOptions.MARGIN
	local width = if PixelScene.landscape() then WndOptions.WIDTH_L else WndOptions.WIDTH_P

	if a == nil or type(a) == "string" then
		local title = a
		local message = ...
		local options = J.JArray.of(select(2, ...))

		local pos = MARGIN
		if title ~= nil then
			local tfTitle = PixelScene.renderTextBlock(title, 9)
			tfTitle:hardlight(Window.TITLE_COLOR)
			tfTitle:setPos(MARGIN, pos)
			tfTitle:maxWidth(width - MARGIN * 2)
			self:add(tfTitle)

			pos = f32(tfTitle:bottom() + 2 * MARGIN)
		end

		self:layoutBody(pos, message, options)
	else
		local icon = a
		local title, message = ...
		local options = J.JArray.of(select(3, ...))

		local pos = 0
		if title ~= nil then
			local tfTitle = Class.make(J.IconTitle, icon, title)
			tfTitle:setRect(0, pos, width, 0)
			self:add(tfTitle)

			pos = f32(tfTitle:bottom() + 2 * MARGIN)
		end

		self:layoutBody(pos, message, options)
	end
end

-- layoutBody(pos, message, options...): the options as arguments or one array
function WndOptions:layoutBody(pos: number, message: string, ...: any)
	local options = ...
	if not J.JArray.isArray(options) then
		options = J.JArray.of(...)
	end
	local PixelScene, Icons = J.PixelScene, J.Icons
	local MARGIN, BUTTON_HEIGHT = WndOptions.MARGIN, WndOptions.BUTTON_HEIGHT
	local width = if PixelScene.landscape() then WndOptions.WIDTH_L else WndOptions.WIDTH_P

	local tfMesage = PixelScene.renderTextBlock(6)
	tfMesage:text(message, width)
	tfMesage:setPos(0, pos)
	self:add(tfMesage)

	-- `float pos`: the sums round to float, which can carry a text height of 77.99999 to a whole pixel
	pos = f32(tfMesage:bottom() + 2 * MARGIN)

	local wnd = self
	for i = 0, options.length - 1 do
		local index = i
		local btn = Class.make(J.RedButton, options[i])
		function btn.onClick(_btn: any)
			wnd:hide()
			wnd:onSelect(index)
		end
		if self:hasIcon(i) then
			btn:icon(self:getIcon(i))
		end
		btn.multiline = true
		self:add(btn)

		if not self:hasInfo(i) then
			btn:setRect(0, pos, width, BUTTON_HEIGHT)
		else
			btn:setRect(0, pos, width - BUTTON_HEIGHT, BUTTON_HEIGHT)
			local info = Class.make(J.IconButton, Icons.get(Icons.INFO))
			function info.onClick(_btn: any)
				wnd:onInfo(index)
			end
			info:setRect(width - BUTTON_HEIGHT, pos, BUTTON_HEIGHT, BUTTON_HEIGHT)
			self:add(info)
		end

		btn:enable(self:enabled(i))

		pos = f32(pos + (BUTTON_HEIGHT + MARGIN))
	end

	self:resize(width, Jm.toInt(f32(pos - MARGIN)))
end

function WndOptions:enabled(_index: number): boolean
	return true
end

function WndOptions:onSelect(_index: number) end

function WndOptions:hasInfo(_index: number): boolean
	return false
end

function WndOptions:onInfo(_index: number) end

function WndOptions:hasIcon(_index: number): boolean
	return false
end

function WndOptions:getIcon(_index: number): any
	return nil
end

return WndOptions
