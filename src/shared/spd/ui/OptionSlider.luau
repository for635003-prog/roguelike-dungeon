-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/OptionSlider.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Abstract: a subclass (or an instance) defines onChange. The anonymous PointerArea is one with its
-- handlers assigned; its own field `pressed` lives on it.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Component = J.Component
local OptionSlider = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.OptionSlider", Component)

function OptionSlider:init(title: string, minTxt: string, maxTxt: string, minVal: number, maxVal: number)
	Component.init(self)
	self.selectedVal = 0
	self.tickDist = 0

	-- shouldn't function if this happens.
	if minVal > maxVal then
		minVal = maxVal
		self.active = false
	end

	self.title:text(title)
	self.minTxt:text(minTxt)
	self.maxTxt:text(maxTxt)

	self.minVal = minVal
	self.maxVal = maxVal

	self.sliderTicks = J.JArray.new((maxVal - minVal) + 1, nil)
	for i = 0, self.sliderTicks.length - 1 do
		self.sliderTicks[i] = Class.make(J.ColorBlock, 1, 9, 0xFF222222)
		self:add(self.sliderTicks[i])
	end
	self:add(self.sliderNode)
end

function OptionSlider:onChange() end

function OptionSlider:getSelectedValue(): number
	return self.selectedVal
end

function OptionSlider:setSelectedValue(val: number)
	self.selectedVal = val
	local sliderNode = self.sliderNode
	sliderNode.x = Jm.toInt(f32(self.x + f32(self.tickDist * (self.selectedVal - self.minVal)))) + 0.5
	sliderNode.y = self.sliderBG.y - 4
	J.PixelScene.align(sliderNode)
end

function OptionSlider:enable(value: boolean)
	self.active = value
	local a = if value then 1.0 else 0.3
	self.title:alpha(a)
	self.minTxt:alpha(a)
	self.maxTxt:alpha(a)
	self.sliderNode:alpha(a)
end

function OptionSlider:createChildren()
	Component.createChildren(self)

	local Chrome, PixelScene, GameMath = J.Chrome, J.PixelScene, J.GameMath
	self.BG = Chrome.get(Chrome.Type.RED_BUTTON)
	self:add(self.BG)
	self.BG:alpha(0.5)

	self.title = PixelScene.renderTextBlock(9)
	self:add(self.title)
	self.minTxt = PixelScene.renderTextBlock(6)
	self:add(self.minTxt)
	self.maxTxt = PixelScene.renderTextBlock(6)
	self:add(self.maxTxt)

	self.sliderBG = Class.make(J.ColorBlock, 1, 1, 0xFF222222)
	self:add(self.sliderBG)
	self.sliderNode = Chrome.get(Chrome.Type.RED_BUTTON)
	self.sliderNode:size(4, 7)

	local slider = self
	local pointerArea = Class.make(J.PointerArea, 0, 0, 0, 0)
	pointerArea.pressed = false

	local function follow(area: any, event: any)
		local p = area:camera():screenToCamera(Jm.toInt(event.current.x), Jm.toInt(event.current.y))
		local sliderBG, sliderNode = slider.sliderBG, slider.sliderNode
		sliderNode.x = GameMath.gate(sliderBG.x - 2, p.x - sliderNode:width() / 2, sliderBG.x + sliderBG:width() - 2)
	end

	function pointerArea.onPointerDown(area: any, event: any)
		area.pressed = true
		follow(area, event)
		slider.sliderNode:brightness(1.5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK)
	end

	function pointerArea.onPointerUp(area: any, event: any)
		if area.pressed then
			follow(area, event)
			local sliderNode = slider.sliderNode
			sliderNode:resetColor()

			-- sets the selected value
			slider.selectedVal = slider.minVal + Jm.round(f32((sliderNode.x - slider.x) / slider.tickDist))
			sliderNode.x = slider.x + slider.tickDist * (slider.selectedVal - slider.minVal) + 0.5
			J.PixelScene.align(sliderNode)
			slider:onChange()
			area.pressed = false
		end
	end

	function pointerArea.onDrag(area: any, event: any)
		if area.pressed then
			follow(area, event)
		end
	end
	self.pointerArea = pointerArea
	self:add(pointerArea)
end

function OptionSlider:layout()
	local PixelScene = J.PixelScene
	local x, y, width = self.x, self.y, self._width

	if self.title:width() > f32(0.6) * width then
		local titleText = self.title._text
		self:remove(self.title)
		self.title = PixelScene.renderTextBlock(6)
		self:add(self.title)
		self.title:text(titleText)
	end

	local title, sliderBG = self.title, self.sliderBG
	title:setPos(x + (width - title:width()) / 2, y + 2)
	PixelScene.align(title)
	sliderBG.y = y + self:height() - 7
	sliderBG.x = x + 2
	sliderBG:size(width - 5, 1)
	self.tickDist = f32(sliderBG:width() / (self.maxVal - self.minVal))
	for i = 0, self.sliderTicks.length - 1 do
		local tick = self.sliderTicks[i]
		tick.y = sliderBG.y - 4
		tick.x = x + 2 + (self.tickDist * i)
		PixelScene.align(tick)
	end

	local minTxt, maxTxt = self.minTxt, self.maxTxt
	minTxt:setPos(x + 1, sliderBG.y - 5 - minTxt:height())
	maxTxt:setPos(x + self:width() - maxTxt:width() - 1, sliderBG.y - 5 - minTxt:height())

	local sliderNode = self.sliderNode
	sliderNode.x = x + self.tickDist * (self.selectedVal - self.minVal) + 0.5
	sliderNode.y = sliderBG.y - 3
	PixelScene.align(sliderNode)

	local pointerArea = self.pointerArea
	pointerArea.x = x
	pointerArea.y = y
	pointerArea._width = self:width()
	pointerArea._height = self:height()

	self.BG:size(self:width(), self:height())
	self.BG.x = x
	self.BG.y = y
end

return OptionSlider
