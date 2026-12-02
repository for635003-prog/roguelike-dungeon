-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/Challenges.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- activeChallenges() and activeChallenges(mask) are one function.

local J = require(script.Parent.Parent.J)
local Class = J.Class

local Challenges = Class.new("com.shatteredpixel.shatteredpixeldungeon.Challenges")

--Some of these internal IDs are outdated and don't represent what these challenges do
Challenges.NO_FOOD = 1
Challenges.NO_ARMOR = 2
Challenges.NO_HEALING = 4
Challenges.NO_HERBALISM = 8
Challenges.SWARM_INTELLIGENCE = 16
Challenges.DARKNESS = 32
Challenges.NO_SCROLLS = 64
Challenges.CHAMPION_ENEMIES = 128
Challenges.STRONGER_BOSSES = 256

Challenges.MAX_VALUE = 511
Challenges.MAX_CHALS = 9

Challenges.NAME_IDS = nil :: any
Challenges.MASKS = nil :: any

function Challenges.__clinit()
	Challenges.NAME_IDS = J.JArray.of(
		"champion_enemies",
		"stronger_bosses",
		"no_food",
		"no_armor",
		"no_healing",
		"no_herbalism",
		"swarm_intelligence",
		"darkness",
		"no_scrolls"
	)

	Challenges.MASKS = J.JArray.of(
		Challenges.CHAMPION_ENEMIES,
		Challenges.STRONGER_BOSSES,
		Challenges.NO_FOOD,
		Challenges.NO_ARMOR,
		Challenges.NO_HEALING,
		Challenges.NO_HERBALISM,
		Challenges.SWARM_INTELLIGENCE,
		Challenges.DARKNESS,
		Challenges.NO_SCROLLS
	)
end

-- activeChallenges() for the run's challenges, activeChallenges(mask) for a mask
function Challenges.activeChallenges(mask: number?): number
	if mask == nil then
		return Challenges.activeChallenges(J.Dungeon.challenges)
	end
	local chCount = 0
	for _, ch in Challenges.MASKS do
		if bit32.band(mask, ch) ~= 0 then
			chCount += 1
		end
	end
	return chCount
end

function Challenges.isItemBlocked(item: any): boolean
	if J.Dungeon.isChallenged(Challenges.NO_HERBALISM) and Class.isA(item, J.Dewdrop) then
		return true
	end

	return false
end

return Challenges
