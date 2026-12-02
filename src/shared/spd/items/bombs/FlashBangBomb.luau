-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/FlashBangBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Bomb = J.Bomb
local FlashBangBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.FlashBangBomb", Bomb)

function FlashBangBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.FLASHBANG or 0
end

function FlashBangBomb:explosionRange(): number
	return 2
end

function FlashBangBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local affected = Class.make(J.ArrayList)
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX and Actor.findChar(i) ~= nil then
			affected:add(Actor.findChar(i))
		end
	end

	local arcs = Class.make(J.ArrayList)
	for _, ch in affected do
		--25% bonus damage and 10 turns of stun
		local damage =
			Jm.round(Jm.f32(J.Random.NormalIntRange(4 + Dungeon.scalingDepth(), 12 + 3 * Dungeon.scalingDepth()) / 4))
		ch:damage(damage, Class.make(J.Electricity))
		if ch:isAlive() then
			J.Buff.prolong(ch, J.Paralysis, J.Paralysis.DURATION)
		end
		arcs:add(Class.make(J.Lightning.Arc, J.DungeonTilemap.tileCenterToWorld(cell), ch.sprite:center()))

		if ch == Dungeon.hero then
			J.GameScene.flash(0x80FFFFFF)
		end

		if ch == Dungeon.hero and not ch:isAlive() then
			J.Badges.validateDeathFromFriendlyMagic()
			J.GLog.n(J.Messages.get(self, "ondeath"))
			Dungeon.fail(self)
		end
	end

	J.CellEmitter.center(cell):burst(J.SparkParticle.FACTORY, 20)
	Dungeon.hero.sprite.parent:addToFront(Class.make(J.Lightning, arcs, nil))
	J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
end

function FlashBangBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

return FlashBangBomb
