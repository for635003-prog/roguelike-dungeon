-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/SmokeScreen.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local SmokeScreen = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.SmokeScreen", Blob)

function SmokeScreen:use(emitter: any)
	Blob.use(self, emitter)
	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.SMOKE), 0.1)
end

function SmokeScreen:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return SmokeScreen
