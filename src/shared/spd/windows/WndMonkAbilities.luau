-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndMonkAbilities.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `listener` holds the anonymous CellSelector.Listener: an instance of it with onSelect
-- and prompt assigned (docs/PORTING.md section 3). Each ability's anonymous RedButton is a
-- RedButton with onClick assigned. Layout arithmetic is in Jm.f32, as Java's floats.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndMonkAbilities = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndMonkAbilities", Window)

local WIDTH_P = 120
local WIDTH_L = 180

local MARGIN = 2

-- the anonymous CellSelector.Listener of the field `listener`
local function makeListener(wnd: any): any
	local Listener = J.CellSelector.Listener
	local l = Class.make(Listener)
	l.onSelect = function(_, cell: number?)
		wnd.abilityBeingUsed:doAbility(J.Dungeon.hero, cell)
	end
	l.prompt = function(_): string?
		return wnd.abilityBeingUsed:targetingPrompt()
	end
	return l
end

function WndMonkAbilities:init(energyBuff: any)
	Window.init(self)
	-- field initializers
	self.abilityBeingUsed = nil
	self.listener = makeListener(self)

	local PixelScene, Messages = J.PixelScene, J.Messages
	local wnd = self

	local width = if PixelScene.landscape() then WIDTH_L else WIDTH_P

	local pos = MARGIN
	local title = PixelScene.renderTextBlock(Messages.titleCase(Messages.get(self, "title")), 9)
	title:hardlight(Window.TITLE_COLOR)
	title:setPos(f32((width - title:width()) / 2), pos)
	title:maxWidth(width - MARGIN * 2)
	self:add(title)

	pos = f32(title:bottom() + 3 * MARGIN)

	for _, abil in J.MonkEnergy.MonkAbility.abilities do
		local text = "_"
			.. Messages.titleCase(abil:name())
			.. " "
			.. Messages.get(self, "energycost", abil:energyCost())
			.. ":_ "
			.. abil:desc()
		local moveBtn = Class.make(J.RedButton, text, 6)
		function moveBtn.onClick(btn: any)
			J.RedButton.onClick(btn)
			wnd:hide()
			if abil:targetingPrompt() ~= nil then
				wnd.abilityBeingUsed = abil
				J.GameScene.selectCell(wnd.listener)
			else
				abil:doAbility(J.Dungeon.hero, nil)
			end
		end
		moveBtn.leftJustify = true
		moveBtn.multiline = true
		moveBtn:setSize(width, moveBtn:reqHeight())
		moveBtn:setRect(0, pos, width, moveBtn:reqHeight())
		moveBtn:enable(abil:usable(energyBuff))
		self:add(moveBtn)
		pos = f32(moveBtn:bottom() + MARGIN)
	end

	self:resize(width, Jm.toInt(pos))
end

return WndMonkAbilities
