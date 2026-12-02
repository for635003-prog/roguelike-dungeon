-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/BuffIcon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructors BuffIcon(Buff, large) and BuffIcon(int, large) are one init, and refresh(Buff)
-- and refresh(int) one method, told apart by the argument's type (a number is an icon).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Image = J.Image
local BuffIcon = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BuffIcon", Image)

local smallFilm: any = nil
local SML_SIZE = 7

local largeFilm: any = nil
local LRG_SIZE = 16

function BuffIcon:init(source: any, large: boolean)
	local Interfaces = J.Assets.Interfaces
	Image.init(self, if large then Interfaces.BUFFS_LARGE else Interfaces.BUFFS_SMALL)
	self.large = large
	self:refresh(source)
end

function BuffIcon:refresh(source: any)
	if type(source) ~= "number" then
		local buff = source
		self:refresh(buff:icon())
		buff:tintIcon(self)
		return
	end
	local icon = source
	local TextureFilm = J.TextureFilm
	if self.large then
		if largeFilm == nil then
			largeFilm = Class.make(TextureFilm, self._texture, LRG_SIZE, LRG_SIZE)
		end
		self:frame(largeFilm:get(icon))
	else
		if smallFilm == nil then
			smallFilm = Class.make(TextureFilm, self._texture, SML_SIZE, SML_SIZE)
		end
		self:frame(smallFilm:get(icon))
	end
end

return BuffIcon
