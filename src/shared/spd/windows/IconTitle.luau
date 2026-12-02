-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/IconTitle.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The four constructors are one init: (), (Item), (Heap), (Image icon, String label). The field
-- `health` shares its name with health(float): it is `_health` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Component = J.Component
local IconTitle = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.IconTitle", Component)

local FONT_SIZE = 9

local GAP = 2

function IconTitle:init(a: any, label: string?)
	Component.init(self)
	self.healthLvl = 0 / 0

	if a == nil and label == nil then
		return
	end
	local Messages = J.Messages
	if Class.isA(a, J.Item) or Class.isA(a, J.Heap) then
		local icon = Class.make(J.ItemSprite)
		self:icon(icon)
		self:label(Messages.titleCase(a:title()))
		icon:view(a)
		self:layout()
	else
		self:icon(a)
		self:label(label :: string)
		self:layout()
	end
end

function IconTitle:createChildren()
	self.imIcon = Class.make(J.Image)
	self:add(self.imIcon)

	self.tfLabel = J.PixelScene.renderTextBlock(Jm.toInt(FONT_SIZE))
	self.tfLabel:hardlight(J.Window.TITLE_COLOR)
	self.tfLabel:setHightlighting(false)
	self:add(self.tfLabel)

	self._health = Class.make(J.HealthBar)
	self:add(self._health)
end

function IconTitle:layout()
	local PixelScene = J.PixelScene
	local health = self._health
	-- the field initializer (NaN) has not run when the constructor of a subclass lays it out early
	local healthLvl = if self.healthLvl == nil then 0 / 0 else self.healthLvl
	local healthVisible = healthLvl == healthLvl
	if health ~= nil then
		health.visible = healthVisible
	else
		healthVisible = false
	end

	local imIcon, tfLabel = self.imIcon, self.tfLabel
	local x, y = self.x, self.y

	imIcon.x = x + (math.max(0, 8 - imIcon:width() / 2))
	imIcon.y = y + (math.max(0, 8 - imIcon:height() / 2))
	PixelScene.align(imIcon)

	local imWidth = Jm.toInt(math.max(imIcon:width(), 16))
	local imHeight = Jm.toInt(math.max(imIcon:height(), 16))

	tfLabel:maxWidth(Jm.toInt(self._width - (imWidth + GAP)))
	tfLabel:setPos(x + imWidth + GAP, if imHeight > tfLabel:height() then y + (imHeight - tfLabel:height()) / 2 else y)
	PixelScene.align(tfLabel)

	if healthVisible then
		health:setRect(tfLabel:left(), tfLabel:bottom(), tfLabel:maxWidth(), 0)
		self._height = math.max(imHeight, health:bottom())
	else
		self._height = math.max(imHeight, tfLabel:height())
	end
end

function IconTitle:reqWidth(): number
	return self.imIcon:width() + self.tfLabel:width() + GAP
end

function IconTitle:icon(icon: any)
	if icon ~= nil then
		self:remove(self.imIcon)
		self.imIcon = icon
		self:add(icon)
	end
end

-- label(String) and label(String, int color)
function IconTitle:label(label: string, color: number?)
	self.tfLabel:text(label)
	if color ~= nil then
		self.tfLabel:hardlight(color)
	end
end

function IconTitle:color(color: number)
	self.tfLabel:hardlight(color)
end

-- alpha() reads it; alpha(float) sets it
function IconTitle:alpha(...: any): number?
	if select("#", ...) == 0 then
		return self.imIcon:alpha()
	end
	local value = ...
	self.tfLabel:alpha(value)
	self.imIcon:alpha(value)
	return nil
end

function IconTitle:health(value: number)
	self.healthLvl = value
	if self._health ~= nil then
		self._health:level(value)
	end
	self:layout()
end

return IconTitle
