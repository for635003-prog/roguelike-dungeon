-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Fire.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- evolve() grows the area as fire catches on: its loop reads the area's edges on every pass, as
-- the original's does, so fire spreads on into the columns and rows it just reached.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Fire = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Fire", Blob)

function Fire:evolve()
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local flamable = level.flamable
	local cell
	local fire

	local freeze = level.blobs:get(J.Freezing)

	local observe = false

	local GameScene = J.GameScene
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left - 1
	while i <= area.right do
		local j = area.top - 1
		while j <= area.bottom do
			cell = i + j * width
			local skip = false
			if cur[cell] > 0 then
				if freeze ~= nil and freeze.volume > 0 and freeze.cur[cell] > 0 then
					freeze:clear(cell)
					cur[cell] = 0
					off[cell] = 0
					skip = true
				else
					Fire.burn(cell)

					fire = cur[cell] - 1
					if fire <= 0 and flamable[cell] then
						level:destroy(cell)

						observe = true
						GameScene.updateMap(cell)
					end
				end
			elseif freeze == nil or freeze.volume <= 0 or freeze.cur[cell] <= 0 then
				if
					flamable[cell]
					and (cur[cell - 1] > 0 or cur[cell + 1] > 0 or cur[cell - width] > 0 or cur[cell + width] > 0)
				then
					fire = 4
					Fire.burn(cell)
					area:union(i, j)
				else
					fire = 0
				end
			else
				fire = 0
			end

			if not skip then
				off[cell] = fire
				self.volume += fire
			end
			j += 1
		end
		i += 1
	end

	if observe then
		Dungeon.observe()
	end
end

function Fire.burn(pos: number)
	local Dungeon = J.Dungeon
	local ch = J.Actor.findChar(pos)
	if ch ~= nil and not ch:isImmune(Fire) then
		J.Buff.affect(ch, J.Burning):reignite(ch)
	end

	local heap = Dungeon.level.heaps:get(pos)
	if heap ~= nil then
		heap:burn()
	end

	local plant = Dungeon.level.plants:get(pos)
	if plant ~= nil then
		plant:wither()
	end
end

function Fire:use(emitter: any)
	Blob.use(self, emitter)
	emitter:pour(J.FlameParticle.FACTORY, 0.03)
end

function Fire:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return Fire
