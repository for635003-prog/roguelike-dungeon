-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/changelist/ChangeButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- not actually a button, but functions as one. `ChangeButton(ChangeIcons, title, String...)` and
-- `ChangeButton(Image, title, String...)` are one init, told apart by the icon's type; the messages
-- are the remaining arguments (or one JArray). The fields `icon`, `title` and `messages` share no
-- name with a method here.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local ChangeButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.changelist.ChangeButton", Component)

function ChangeButton:init(icon: any, title: string, ...: any)
	local messages = ...
	if not J.JArray.isArray(messages) then
		messages = J.JArray.of(...)
	end
	if Class.isA(icon, J.ChangeIcons) then
		icon = icon:get()
	end
	self.icon = nil
	self.title = nil
	self.messages = nil
	Component.init(self)

	self.icon = icon
	self:add(self.icon)

	self.title = J.Messages.titleCase(title)
	self.messages = messages

	self:layout()
end

function ChangeButton:onClick()
	J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, f32(0.7), f32(0.7), f32(1.2))
	J.ChangesScene.showChangeInfo(Class.make(J.Image, self.icon), self.title, self.messages)
end

function ChangeButton:layout()
	Component.layout(self)

	local icon = self.icon
	icon.x = f32(self.x + f32(f32(self._width - f32(icon:width())) / 2))
	icon.y = f32(self.y + f32(f32(self._height - f32(icon:height())) / 2))
	J.PixelScene.align(icon)
end

return ChangeButton
