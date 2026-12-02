-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndInfoMob.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private static MobTitle is `WndInfoMob.MobTitle`; its field `name` is `_name` and `health`
-- `_health` (the field rule beside Component's methods and IconTitle's). HealthBar and
-- BuffIndicator are the HUD package's: a MobTitle needs both, as the original's does.
-- Mob's `sprite()` is `sprite_()` in the port.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local WndTitledMessage = J.WndTitledMessage
local WndInfoMob = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoMob", WndTitledMessage)

local MobTitle

function WndInfoMob:init(mob: any)
	WndTitledMessage.init(self, Class.make(MobTitle, mob), mob:info())
end

MobTitle = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndInfoMob$MobTitle", J.Component)
WndInfoMob.MobTitle = MobTitle

local GAP = 2

function MobTitle:init(mob: any)
	J.Component.init(self)

	local PixelScene, Messages, Char = J.PixelScene, J.Messages, J.Char

	self._name = PixelScene.renderTextBlock(Messages.titleCase(mob:name()), 9)
	self._name:hardlight(J.Window.TITLE_COLOR)
	self:add(self._name)

	self.image = mob:sprite_()
	self:add(self.image)
	self._health = Class.make(J.HealthBar)
	self._health:level(mob)
	if not Char.hasProp(mob, Char.Property.OBJECT) then
		self:add(self._health)
	end
	self.buffs = Class.make(J.BuffIndicator, mob, false)
	if not Char.hasProp(mob, Char.Property.OBJECT) then
		self:add(self.buffs)
	end
end

function MobTitle:layout()
	local image, name, health, buffs = self.image, self._name, self._health, self.buffs
	local BuffIndicator = J.BuffIndicator

	image.x = 0
	image.y = math.max(0, f32(name:height() + health:height() - image:height()))
	local w = f32(self._width - image:width() - GAP)
	name:setPos(
		f32(self.x + image:width() + GAP),
		if image:height() > name:height() then f32(self.y + f32(image:height() - name:height()) / 2) else self.y
	)
	health:setRect(f32(image:width() + GAP), f32(name:bottom() + GAP), w, health:height())
	buffs.maxBuffs = 50 -- infinite, effectively
	buffs:setRect(name:right(), f32(name:bottom() - BuffIndicator.SIZE_SMALL - 2), f32(w - name:width()), 8)
	-- If buff bar doesn't have enough room, move it below
	if not buffs:allBuffsVisible() then
		buffs:setRect(0, health:bottom(), self._width, 8)
		self._height = math.max(f32(image.y + image:height()), buffs:bottom())
	else
		self._height = math.max(f32(image.y + image:height()), health:bottom())
	end
end

return WndInfoMob
