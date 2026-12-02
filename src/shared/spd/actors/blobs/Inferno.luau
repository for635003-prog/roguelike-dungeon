-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Inferno.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Inferno = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Inferno", Blob)

function Inferno:evolve()
	Blob.evolve(self)

	local cell
	local observe = false

	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Fire = J.Fire
	local fire = level.blobs:get(Fire)
	local freeze = level.blobs:get(J.Freezing)

	local bliz = level.blobs:get(J.Blizzard)

	local GameScene = J.GameScene
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left - 1
	while i <= area.right do
		local j = area.top - 1
		while j <= area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				if fire ~= nil then
					fire:clear(cell)
				end
				if freeze ~= nil then
					freeze:clear(cell)
				end

				if bliz ~= nil and bliz.volume > 0 and bliz.cur[cell] > 0 then
					bliz:clear(cell)
					cur[cell] = 0
					off[cell] = 0
				else
					Fire.burn(cell)

					if level.flamable[cell] then
						level:destroy(cell)

						observe = true
						GameScene.updateMap(cell)
					end
				end
			elseif
				level.flamable[cell]
				and (cur[cell - 1] > 0 or cur[cell + 1] > 0 or cur[cell - width] > 0 or cur[cell + width] > 0)
			then
				if fire == nil or fire.cur == nil or fire.cur[cell] == 0 then
					J.GameScene.add(Fire.seed(cell, 4, Fire))
				end
			end
			j += 1
		end
		i += 1
	end

	if observe then
		Dungeon.observe()
	end
end

function Inferno:use(emitter: any)
	Blob.use(self, emitter)

	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.INFERNO, true), 0.4)
end

function Inferno:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return Inferno
