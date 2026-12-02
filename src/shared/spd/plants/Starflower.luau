-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/plants/Starflower.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Plant = J.Plant
local Starflower = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Starflower", Plant)

local Seed = Class.new("com.shatteredpixel.shatteredpixeldungeon.plants.Starflower$Seed", Plant.Seed)
Starflower.Seed = Seed

function Starflower:init()
	Plant.init(self)
	self.image = 9
	self.seedClass = Seed
end

function Starflower:activate(ch: any)
	local Buff = J.Buff

	if ch ~= nil then
		local Bless = J.Bless
		Buff.prolong(ch, Bless, Bless.DURATION)
		if J.Dungeon.level.heroFOV[ch.pos] then
			Class.make(J.Flare, 6, 32):color(0xFFFF00, true):show(ch.sprite, 2)
		end
		if Class.isA(ch, J.Hero) and ch.subClass == J.HeroSubClass.WARDEN then
			local Recharging = J.Recharging
			Buff.prolong(ch, Recharging, Recharging.DURATION)
			local SpellSprite = J.SpellSprite
			SpellSprite.show(ch, SpellSprite.CHARGE)
		end
	end
end

function Seed:init()
	Plant.Seed.init(self)
	self._image = J.ItemSpriteSheet.SEED_STARFLOWER or 0

	self.plantClass = Starflower
end

function Seed:value(): number
	return 30 * self._quantity
end

function Seed:energyVal(): number
	return 3 * self._quantity
end

return Starflower
