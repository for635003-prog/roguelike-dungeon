-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/glwrap/Blending.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The global blend state, read by NoosaScript for every draw. Roblox GUI only blends normally, so
-- light (additive) mode is recorded and the presenter approximates it (docs/DECISIONS.md A3).

local Blending = {}

Blending.enabled = true
Blending.light = false

function Blending.useDefault()
	Blending.enable()
	Blending.setNormalMode()
end

function Blending.enable()
	Blending.enabled = true
end

function Blending.disable()
	Blending.enabled = false
end

function Blending.setNormalMode()
	Blending.light = false
end

function Blending.setLightMode()
	Blending.light = true
end

return Blending
