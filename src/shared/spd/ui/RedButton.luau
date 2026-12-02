-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/RedButton.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local StyledButton = J.StyledButton
local RedButton = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.RedButton", StyledButton)

-- new RedButton(label) or (label, size)
function RedButton:init(label: string, size: number?)
	StyledButton.init(self, J.Chrome.Type.RED_BUTTON, label, size or 9)
end

return RedButton
