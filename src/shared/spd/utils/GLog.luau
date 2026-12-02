-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/utils/GLog.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The game log: each line goes out on the GLog.update signal, which the GameLog UI listens to.
-- The Object... args are Luau varargs; with any, the text goes through Messages.format.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local GLog = Class.new("com.shatteredpixel.shatteredpixeldungeon.utils.GLog")

GLog.TAG = "GAME"

GLog.POSITIVE = "++ "
GLog.NEGATIVE = "-- "
GLog.WARNING = "** "
GLog.HIGHLIGHT = "@@ "

GLog.NEW_LINE = "\n"

function GLog.__clinit()
	GLog.update = Class.make(J.Signal)
end

function GLog.newLine()
	GLog.update:dispatch(GLog.NEW_LINE)
end

function GLog.i(text: string, ...: any)
	if select("#", ...) > 0 then
		text = J.Messages.format(text, ...)
	end

	J.DeviceCompat.log(GLog.TAG, text)
	GLog.update:dispatch(text)
end

function GLog.p(text: string, ...: any)
	GLog.i(GLog.POSITIVE .. text, ...)
end

function GLog.n(text: string, ...: any)
	GLog.i(GLog.NEGATIVE .. text, ...)
end

function GLog.w(text: string, ...: any)
	GLog.i(GLog.WARNING .. text, ...)
end

function GLog.h(text: string, ...: any)
	GLog.i(GLog.HIGHLIGHT .. text, ...)
end

return GLog
