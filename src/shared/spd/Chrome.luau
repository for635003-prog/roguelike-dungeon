-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Chrome.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local Chrome = Class.new("com.shatteredpixel.shatteredpixeldungeon.Chrome")

Chrome.Type = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.Chrome$Type", {
	"TOAST",
	"TOAST_TR",
	"TOAST_TR_HEAVY",
	"TOAST_WHITE",
	"WINDOW",
	"WINDOW_SILVER",
	"RED_BUTTON",
	"GREY_BUTTON",
	"GREY_BUTTON_TR",
	"TAG",
	"GEM",
	"SCROLL",
	"TAB_SET",
	"TAB_SELECTED",
	"TAB_UNSELECTED",
	"BLANK",
})

function Chrome.get(type: any): any
	local NinePatch = J.NinePatch
	local Asset = J.Assets.Interfaces.CHROME
	local name = type:name()
	if name == "WINDOW" then
		return Class.make(NinePatch, Asset, 0, 0, 20, 20, 6)
	elseif name == "WINDOW_SILVER" then
		return Class.make(NinePatch, Asset, 86, 0, 22, 22, 7)
	elseif name == "TOAST" then
		return Class.make(NinePatch, Asset, 20, 0, 9, 9, 4)
	elseif name == "TOAST_TR" or name == "GREY_BUTTON_TR" then
		return Class.make(NinePatch, Asset, 20, 9, 9, 9, 4)
	elseif name == "TOAST_TR_HEAVY" then
		return Class.make(NinePatch, Asset, 29, 9, 9, 9, 4)
	elseif name == "TOAST_WHITE" then
		return Class.make(NinePatch, Asset, 29, 0, 9, 9, 4)
	elseif name == "RED_BUTTON" then
		return Class.make(NinePatch, Asset, 38, 0, 6, 6, 2)
	elseif name == "GREY_BUTTON" then
		return Class.make(NinePatch, Asset, 38, 6, 6, 6, 2)
	elseif name == "TAG" then
		return Class.make(NinePatch, Asset, 22, 18, 16, 14, 3)
	elseif name == "GEM" then
		return Class.make(NinePatch, Asset, 0, 32, 32, 32, 13)
	elseif name == "SCROLL" then
		return Class.make(NinePatch, Asset, 32, 32, 32, 32, 5, 11, 5, 11)
	elseif name == "TAB_SET" then
		return Class.make(NinePatch, Asset, 64, 0, 20, 20, 6)
	elseif name == "TAB_SELECTED" then
		return Class.make(NinePatch, Asset, 65, 22, 8, 13, 3, 7, 3, 5)
	elseif name == "TAB_UNSELECTED" then
		return Class.make(NinePatch, Asset, 75, 22, 8, 13, 3, 7, 3, 5)
	elseif name == "BLANK" then
		return Class.make(NinePatch, Asset, 45, 0, 1, 1, 0, 0, 0, 0)
	end
	return nil
end

return Chrome
