-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/Tooltip.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private field `parent` (the component it describes) hides Gizmo's `parent` (the group it
-- is in): here it is `parent_`, as FogOfWar's `visible_` (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local Tooltip = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.Tooltip", Component)

-- tooltips require .5 seconds to appear, fade in over .1 second
-- they then persist until none are visible for .25 seconds or more
local tooltipAlpha = -5
local lastUsedTime = -1

function Tooltip.resetLastUsedTime()
	lastUsedTime = -1
	tooltipAlpha = -5
end

function Tooltip:init(parent: any, msg: string, maxWidth: number)
	Component.init(self)
	self.text:text(msg, maxWidth)
	self:layout()

	self.parent_ = parent
	self.parentDims = Class.make(J.RectF, parent:left(), parent:top(), parent:right(), parent:bottom())

	local Game, GameMath = J.Game, J.GameMath
	if lastUsedTime == -1 or lastUsedTime > Game.timeTotal then
		tooltipAlpha = -5
	else
		local elapsed = f32(Game.timeTotal - lastUsedTime)
		if elapsed >= f32(0.25) or tooltipAlpha < 1 then
			tooltipAlpha = -5
		end
	end
	lastUsedTime = Game.timeTotal
	self.bg:alpha(GameMath.gate(0, tooltipAlpha, 1))
	self.text:alpha(GameMath.gate(0, tooltipAlpha, 1))
end

function Tooltip:createChildren()
	Component.createChildren(self)

	local Chrome = J.Chrome
	self.bg = Chrome.get(Chrome.Type.TOAST_TR_HEAVY)
	self:add(self.bg)

	self.text = J.PixelScene.renderTextBlock(6)
	self:add(self.text)
end

function Tooltip:update()
	-- kill this tooltip if the parent is removed or moved in any way
	local parent, dims = self.parent_, self.parentDims
	if
		not parent.exists
		or not parent:isActive()
		or not parent:isVisible()
		or dims.left ~= parent:left()
		or dims.top ~= parent:top()
		or dims.right ~= parent:right()
		or dims.bottom ~= parent:bottom()
	then
		self:killAndErase()
		return
	end

	Component.update(self)
	local Game, GameMath = J.Game, J.GameMath
	tooltipAlpha = math.min(1, f32(tooltipAlpha + f32(10 * Game.elapsed)))
	lastUsedTime = Game.timeTotal

	self.bg:alpha(GameMath.gate(0, tooltipAlpha, 1))
	self.text:alpha(GameMath.gate(0, tooltipAlpha, 1))
end

function Tooltip:layout()
	local bg, text = self.bg, self.text
	text:setPos(self.x + bg:marginLeft(), self.y + bg:marginTop())
	bg.x = self.x
	bg.y = self.y
	bg:size(text:width() + bg:marginHor(), text:height() + bg:marginVer())

	self._width = bg._width
	self._height = bg._height
end

return Tooltip
