-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/HolyBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Bomb = J.Bomb
local HolyBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.HolyBomb", Bomb)

function HolyBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.HOLY_BOMB or 0
end

function HolyBomb:explosionRange(): number
	return 2
end

function HolyBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	if Dungeon.level.heroFOV[cell] then
		Class.make(J.Flare, 10, 64):show(Dungeon.hero.sprite.parent, J.DungeonTilemap.tileCenterToWorld(cell), 2)
	end

	local affected = Class.make(J.ArrayList)

	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX then
			local ch = J.Actor.findChar(i)
			if ch ~= nil then
				affected:add(ch)
			end
		end
	end

	local Property = J.Char.Property
	for _, ch in affected do
		if ch:properties():contains(Property.UNDEAD) or ch:properties():contains(Property.DEMONIC) then
			ch.sprite:emitter():start(J.ShadowParticle.UP, Jm.f32(0.05), 10)

			--bomb deals an additional 50% damage to unholy enemies
			local damage = Jm.round(
				Jm.f32(
					J.Random.NormalIntRange(Dungeon.scalingDepth() + 4, 12 + 3 * Dungeon.scalingDepth()) * Jm.f32(0.5)
				)
			)
			ch:damage(damage, Class.make(HolyBomb.HolyDamage))
		end
	end

	J.Sample.INSTANCE:play(J.Assets.Sounds.READ)
end

local HolyDamage = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.HolyBomb$HolyDamage")
HolyBomb.HolyDamage = HolyDamage

function HolyBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

return HolyBomb
