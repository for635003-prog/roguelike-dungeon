-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Alchemy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Alchemy = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Alchemy", Blob)

function Alchemy:init()
	Blob.init(self)
	self.alwaysVisible = true

	self.pos = 0
end

function Alchemy:landmark(): any
	return J.Notes.Landmark.ALCHEMY
end

function Alchemy:evolve()
	local level = J.Dungeon.level
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local cell
	local i = area.top - 1
	while i <= area.bottom do
		local j = area.left - 1
		while j <= area.right do
			cell = j + i * width
			if level:insideMap(cell) then
				off[cell] = cur[cell]

				self.volume += off[cell]
			end
			j += 1
		end
		i += 1
	end
end

function Alchemy:use(emitter: any)
	Blob.use(self, emitter)
	local Speck = J.Speck
	emitter:start(Speck.factory(Speck.BUBBLE), 0.33, 0)
end

return Alchemy
