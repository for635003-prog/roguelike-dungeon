-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfSnapFreeze.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfSnapFreeze =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfSnapFreeze", ExoticPotion)

function PotionOfSnapFreeze:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_SNAPFREEZ
end

function PotionOfSnapFreeze:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	if Dungeon.level.heroFOV[cell] then
		self:identify()

		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end

	local Roots = J.Roots
	for _, offset in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[cell + offset] then
			J.Freezing.affect(cell + offset)

			local ch = J.Actor.findChar(cell + offset)
			if ch ~= nil then
				J.Buff.prolong(ch, Roots, Roots.DURATION * 2)
			end
		end
	end
end

return PotionOfSnapFreeze
