-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Regrowth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Regrowth = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Regrowth", Blob)

function Regrowth:evolve()
	Blob.evolve(self)

	if self.volume > 0 then
		local Dungeon = J.Dungeon
		local level = Dungeon.level
		local Terrain = J.Terrain
		local Actor = J.Actor
		local GameScene = J.GameScene
		local width = level:width()
		local area = self.area
		local cur, off = self.cur, self.off
		local cell
		local i = area.left
		while i < area.right do
			local j = area.top
			while j < area.bottom do
				cell = i + j * width
				if off[cell] > 0 then
					local c = level.map[cell]
					local c1 = c
					if c == Terrain.EMPTY or c == Terrain.EMBERS or c == Terrain.EMPTY_DECO then
						c1 = if cur[cell] > 9 and Actor.findChar(cell) == nil then Terrain.HIGH_GRASS else Terrain.GRASS
					elseif
						(c == Terrain.GRASS or c == Terrain.FURROWED_GRASS)
						and cur[cell] > 9
						and level.plants:get(cell) == nil
						and Actor.findChar(cell) == nil
					then
						c1 = Terrain.HIGH_GRASS
					end

					if c1 ~= c then
						J.Level.set(cell, c1)
						GameScene.updateMap(cell)
					end

					local ch = Actor.findChar(cell)
					if ch ~= nil and not ch:isImmune(Class.of(self)) and off[cell] > 1 then
						J.Buff.prolong(ch, J.Roots, J.Actor.TICK)
					end
				end
				j += 1
			end
			i += 1
		end
		Dungeon.observe()
	end
end

function Regrowth:use(emitter: any)
	Blob.use(self, emitter)

	emitter:start(J.LeafParticle.LEVEL_SPECIFIC, 0.2, 0)
end

return Regrowth
