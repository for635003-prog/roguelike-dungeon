-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfDeepSleep.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfDeepSleep = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfDeepSleep", Runestone)

function StoneOfDeepSleep:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_SLEEP or 0
end

function StoneOfDeepSleep:activate(cell: number)
	local Actor = J.Actor
	if Actor.findChar(cell) ~= nil then
		local c = Actor.findChar(cell)

		if Class.isA(c, J.Mob) then
			local MagicalSleep = J.MagicalSleep
			J.Buff.affect(c, MagicalSleep)
			local Speck = J.Speck
			c.sprite:centerEmitter():start(Speck.factory(Speck.NOTE), J.Jm.f32(0.3), 5)
		end
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.LULLABY)
end

return StoneOfDeepSleep
