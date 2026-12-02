-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Foliage.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Foliage = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Foliage", Blob)

function Foliage:landmark(): any
	return J.Notes.Landmark.GARDEN
end

function Foliage:evolve()
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Terrain = J.Terrain
	local map = level.map

	local seen = false

	local fire = level.blobs:get(J.Fire)

	local NEIGHBOURS9 = J.PathFinder.NEIGHBOURS9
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
			if cur[cell] > 0 then
				off[cell] = cur[cell]
				self.volume += off[cell]

				if map[cell] == Terrain.EMBERS then
					--only turn terrain into grass if no fire is adjacent to it
					local valid = true
					if fire ~= nil and fire.volume > 0 then
						for _, k in NEIGHBOURS9 do
							if fire.cur[cell + k] > 0 then
								valid = false
							end
						end
					end
					if valid then
						J.Level.set(cell, Terrain.GRASS)
						GameScene.updateMap(cell)
					end
				end

				seen = seen or level.visited[cell]
			else
				off[cell] = 0
			end
			j += 1
		end
		i += 1
	end

	local hero = Dungeon.hero
	if hero:isAlive() and cur[hero.pos] > 0 then
		local s = J.Buff.affect(hero, J.Shadows)
		if s ~= nil then
			s:prolong()
		end
	end
end

function Foliage:use(emitter: any)
	Blob.use(self, emitter)
	emitter:start(J.ShaftParticle.FACTORY, 0.9, 0)
end

function Foliage:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return Foliage
