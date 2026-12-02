-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/ArcaneBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Bomb = J.Bomb
local ArcaneBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.ArcaneBomb", Bomb)

function ArcaneBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.ARCANE_BOMB or 0
end

function ArcaneBomb:explodesDestructively(): boolean
	return false
end

function ArcaneBomb:explosionRange(): number
	return 2
end

function ArcaneBomb:createFuse(): any
	return Class.make(ArcaneBomb.ArcaneBombFuse)
end

function ArcaneBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local affected = Class.make(J.ArrayList)

	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX then
			J.CellEmitter.get(i):burst(J.ElmoParticle.FACTORY, 10)
			local ch = J.Actor.findChar(i)
			if ch ~= nil then
				affected:add(ch)
			end
		end
	end

	for _, ch in affected do
		--pierces armor, and damage in 5x5 instead of 3x3
		local damage = Jm.round(J.Random.NormalIntRange(4 + Dungeon.scalingDepth(), 12 + 3 * Dungeon.scalingDepth()))
		ch:damage(damage, self)
		if ch == Dungeon.hero and not ch:isAlive() then
			J.Badges.validateDeathFromFriendlyMagic()
			Dungeon.fail(self)
		end
	end
end

function ArcaneBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

--normal fuse logic, but with particle effects
local Fuse = Bomb.Fuse
local ArcaneBombFuse = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.ArcaneBomb$ArcaneBombFuse", Fuse)
ArcaneBomb.ArcaneBombFuse = ArcaneBombFuse

function ArcaneBombFuse:init()
	Fuse.init(self)
	self.gooWarnEmitters = Class.make(J.ArrayList)
end

--particle effect addition is delayed using an actor to ensure things like gamescene is set up when loading
function ArcaneBombFuse:ignite(bomb: any): any
	Fuse.ignite(self, bomb)
	local Actor = J.Actor
	local a = Class.make(Actor)
	a._actPriority = Actor.VFX_PRIO
	a.act = function(this: any): boolean
		local Dungeon = J.Dungeon
		local bombPos = -1
		for _, heap in Dungeon.level.heaps:valueList() do
			if heap.items:contains(bomb) then
				bombPos = heap.pos
			end
		end
		if bombPos ~= -1 then
			local PathFinder = J.PathFinder
			PathFinder.buildDistanceMap(bombPos, J.BArray.not_(Dungeon.level.solid, nil), bomb:explosionRange())
			for i = 0, PathFinder.distance.length - 1 do
				if PathFinder.distance[i] < Jm.INT_MAX then
					local e = J.CellEmitter.get(i)
					if e ~= nil then
						e:pour(J.GooSprite.GooParticle.FACTORY, Jm.f32(0.03))
						self.gooWarnEmitters:add(e)
					end
				end
			end
		end
		Actor.remove(this)
		return true
	end
	Actor.add(a)
	return self
end

function ArcaneBombFuse:snuff()
	Fuse.snuff(self)
	for _, e in self.gooWarnEmitters do
		e.on = false
	end
	self.gooWarnEmitters:clear()
end

return ArcaneBomb
