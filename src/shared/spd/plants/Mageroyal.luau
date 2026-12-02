-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Mageroyal.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Plant = J.Plant
local Mageroyal = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Mageroyal", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Mageroyal$Seed", Plant.Seed)
Mageroyal.Seed = Seed

function Mageroyal:init()
	Plant.init(self)
	self.image = 7
	self.seedClass = Seed
end

function Mageroyal:activate(ch: any)
	if ch ~= nil then
		J.PotionOfHealing.cure(ch)

		if Class.isA(ch, J.Hero) then
			J.GLog.i(J.Messages.get(self, "refreshed"))

			if ch.subClass == J.HeroSubClass.WARDEN then
				local BlobImmunity = J.BlobImmunity
				J.Buff.affect(ch, BlobImmunity, Jm.f32(BlobImmunity.DURATION / 2))
			end
		end
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_MAGEROYAL or 0

	self.plantClass = Mageroyal
end

return Mageroyal
