-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/BannerSprites.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local BannerSprites = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.BannerSprites")

BannerSprites.Type = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.effects.BannerSprites$Type", {
	"TITLE_PORT",
	"TITLE_GLOW_PORT",
	"TITLE_LAND",
	"TITLE_GLOW_LAND",
	"BOSS_SLAIN",
	"GAME_OVER",
})

-- each type's rect of banners.png: left, top, right, bottom
local RECTS = {
	TITLE_PORT = { 0, 0, 139, 100 },
	TITLE_GLOW_PORT = { 139, 0, 278, 100 },
	TITLE_LAND = { 0, 100, 240, 157 },
	TITLE_GLOW_LAND = { 240, 100, 480, 157 },
	BOSS_SLAIN = { 0, 157, 127, 225 },
	GAME_OVER = { 128, 157, 256, 192 },
}

function BannerSprites.get(type: any): any
	local icon = Class.make(J.Image, J.Assets.Interfaces.BANNERS)
	local r = RECTS[type:name()]
	if r then
		icon:frame(icon._texture:uvRect(r[1], r[2], r[3], r[4]))
	end
	return icon
end

return BannerSprites
