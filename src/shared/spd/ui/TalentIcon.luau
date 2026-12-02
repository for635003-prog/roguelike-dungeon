-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/TalentIcon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- new TalentIcon(Talent) and new TalentIcon(int icon) are one init, told apart by the argument.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local TalentIcon = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.TalentIcon", Image)

local film: any = nil
local SIZE = 16

function TalentIcon:init(icon: any)
	if type(icon) ~= "number" then
		icon = icon:icon()
	end
	Image.init(self, J.Assets.Interfaces.TALENT_ICONS)

	if film == nil then
		film = Class.make(J.TextureFilm, self._texture, SIZE, SIZE)
	end

	self:frame(film:get(icon))
end

return TalentIcon
