-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Blizzard.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Blizzard = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Blizzard", Blob)

function Blizzard:evolve()
	Blob.evolve(self)

	local cell

	local level = J.Dungeon.level
	local Freezing = J.Freezing
	local fire = level.blobs:get(J.Fire)
	local freeze = level.blobs:get(Freezing)

	local inf = level.blobs:get(J.Inferno)

	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				if fire ~= nil then
					fire:clear(cell)
				end
				if freeze ~= nil then
					freeze:clear(cell)
				end

				if inf ~= nil and inf.volume > 0 and inf.cur[cell] > 0 then
					inf:clear(cell)
					cur[cell] = 0
					off[cell] = 0
				else
					Freezing.freeze(cell)
					Freezing.freeze(cell)
				end
			end
			j += 1
		end
		i += 1
	end
end

function Blizzard:use(emitter: any)
	Blob.use(self, emitter)
	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.BLIZZARD, true), 0.4)
end

function Blizzard:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return Blizzard
