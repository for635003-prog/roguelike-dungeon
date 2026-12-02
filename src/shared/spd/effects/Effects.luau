-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/effects/Effects.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Effects = Class.new("com.shatteredpixel.shatteredpixeldungeon.effects.Effects")

Effects.Type = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.effects.Effects$Type", {
	"RIPPLE",
	"LIGHTNING",
	"WOUND",
	"EXCLAMATION",
	"CHAIN",
	"ETHEREAL_CHAIN",
	"DEATH_RAY",
	"LIGHT_RAY",
	"HEALTH_RAY",
})

-- each type's rect of effects.png: left, top, right, bottom
local RECTS = {
	RIPPLE = { 0, 0, 16, 16 },
	LIGHTNING = { 16, 0, 32, 8 },
	WOUND = { 16, 8, 32, 16 },
	EXCLAMATION = { 0, 16, 6, 25 },
	CHAIN = { 6, 16, 11, 22 },
	ETHEREAL_CHAIN = { 11, 16, 16, 22 },
	DEATH_RAY = { 16, 16, 32, 24 },
	LIGHT_RAY = { 16, 23, 32, 31 },
	HEALTH_RAY = { 16, 30, 32, 38 },
}

function Effects.get(type: any): any
	local icon = Class.make(J.Image, J.Assets.Effects.EFFECTS)
	local r = RECTS[type:name()]
	if r then
		icon:frame(icon._texture:uvRect(r[1], r[2], r[3], r[4]))
	end
	return icon
end

return Effects
