-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndChallenges.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Each anonymous info IconButton is an IconButton with onClick assigned.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndChallenges = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndChallenges", Window)

local WIDTH = 120
local TTL_HEIGHT = 16
local BTN_HEIGHT = 16
local GAP = 1

function WndChallenges:init(checked: number, editable: boolean)
	Window.init(self)

	local PixelScene, Messages, Challenges, Icons = J.PixelScene, J.Messages, J.Challenges, J.Icons

	self.editable = editable

	local title = PixelScene.renderTextBlock(Messages.get(self, "title"), 12)
	title:hardlight(Window.TITLE_COLOR)
	title:setPos(f32(WIDTH - title:width()) / 2, f32(TTL_HEIGHT - title:height()) / 2)
	PixelScene.align(title)
	self:add(title)

	self.boxes = Class.make(J.ArrayList)

	local pos = TTL_HEIGHT
	for i = 0, Challenges.NAME_IDS.length - 1 do
		local challenge = Challenges.NAME_IDS[i]

		local cb = Class.make(J.CheckBox, Messages.titleCase(Messages.get(Challenges, challenge)))
		cb:checked(bit32.band(checked, Challenges.MASKS[i]) ~= 0)
		cb.active = editable

		if i > 0 then
			pos = f32(pos + GAP)
		end
		cb:setRect(0, pos, WIDTH - 16, BTN_HEIGHT)

		self:add(cb)
		self.boxes:add(cb)

		local IconButton = J.IconButton
		local info = Class.make(IconButton, Icons.get(Icons.INFO))
		function info.onClick(btn: any)
			IconButton.onClick(btn)
			J.ShatteredPixelDungeon
				.scene()
				:add(Class.make(J.WndMessage, Messages.get(Challenges, challenge .. "_desc")))
		end
		info:setRect(cb:right(), pos, 16, BTN_HEIGHT)
		self:add(info)

		pos = cb:bottom()
	end

	self:resize(WIDTH, Jm.toInt(pos))
end

function WndChallenges:onBackPressed()
	if self.editable then
		local Challenges = J.Challenges
		local value = 0
		for i = 0, self.boxes:size() - 1 do
			if self.boxes:get(i):checked() then
				value = bit32.bor(value, Challenges.MASKS[i])
			end
		end
		J.SPDSettings.challenges(value)
	end

	Window.onBackPressed(self)
end

return WndChallenges
