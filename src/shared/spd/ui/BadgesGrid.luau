-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/BadgesGrid.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static class BadgeButton is `BadgesGrid.BadgeButton`. Component's `width`/`height`
-- fields are `_width`/`_height`. The float maths of layout runs in Jm.f32 as Java's floats do (the
-- column count is rounded from it).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Component = J.Component
local Button = J.Button
local BadgesGrid = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BadgesGrid", Component)

local BadgeButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BadgesGrid$BadgeButton", Button)
BadgesGrid.BadgeButton = BadgeButton

function BadgesGrid:init(global: boolean)
	Component.init(self)
	self.badgeButtons = Class.make(J.ArrayList)

	local Badges = J.Badges
	for _, badge in Badges.filterReplacedBadges(global) do
		if badge.type == Badges.BadgeType.HIDDEN then
			continue
		end

		local button = Class.make(BadgeButton, badge, true)
		self:add(button)
		self.badgeButtons:add(button)
	end

	if global then
		local lockedBadges = Class.make(J.ArrayList)
		for _, badge in Badges.Badge.values() do
			if badge.type ~= Badges.BadgeType.HIDDEN and not Badges.isUnlocked(badge) then
				lockedBadges:add(badge)
			end
		end
		Badges.filterBadgesWithoutPrerequisites(lockedBadges)

		for _, badge in lockedBadges do
			local button = Class.make(BadgeButton, badge, false)
			self:add(button)
			self.badgeButtons:add(button)
		end
	end
end

function BadgesGrid:layout()
	Component.layout(self)

	local count = self.badgeButtons:size()
	--determines roughly how much space each badge will get ideally, determines columns based on that
	local badgeArea = f32(math.sqrt(f32(f32(self._width * self._height) / count)))
	local nCols = Jm.round(f32(self._width / badgeArea))

	local nRows = Jm.toInt(math.ceil(f32(count / nCols)))

	local badgeWidth = f32(self:width() / nCols)
	local badgeHeight = f32(self:height() / nRows)

	for i = 0, count - 1 do
		local row = i // nCols
		local col = i % nCols
		local button = self.badgeButtons:get(i)
		button:setPos(
			self:left() + col * badgeWidth + (badgeWidth - button:width()) / 2,
			self:top() + row * badgeHeight + (badgeHeight - button:height()) / 2
		)
		J.PixelScene.align(button)
	end
end

-- ---------- BadgeButton ----------

function BadgeButton:init(badge: any, unlocked: boolean)
	Button.init(self)

	self.badge = badge
	self.unlocked = unlocked

	self.icon = J.BadgeBanner.image(badge.image)
	if not unlocked then
		self.icon:brightness(f32(0.4))
	end
	self:add(self.icon)

	self:setSize(self.icon:width(), self.icon:height())
end

function BadgeButton:layout()
	Button.layout(self)

	local icon = self.icon
	icon.x = self.x + (self._width - icon:width()) / 2
	icon.y = self.y + (self._height - icon:height()) / 2
end

function BadgeButton:update()
	Button.update(self)

	if self.unlocked and J.Random.Float() < J.Game.elapsed * 0.1 then
		J.BadgeBanner.highlight(self.icon, self.badge.image)
	end
end

function BadgeButton:onPointerDown()
	self.icon:brightness(if self.unlocked then f32(1.5) else f32(0.6))
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, 0.7, 0.7, 1.2)
end

function BadgeButton:onPointerUp()
	self.icon:brightness(if self.unlocked then 1 else f32(0.4))
end

function BadgeButton:onClick()
	J.Game.scene():addToFront(Class.make(J.WndBadge, self.badge, self.unlocked))
end

function BadgeButton:hoverText(): string?
	return self.badge:title()
end

return BadgesGrid
