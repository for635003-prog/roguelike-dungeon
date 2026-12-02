-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/StormCloud.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local StormCloud = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.StormCloud", Blob)

function StormCloud:evolve()
	Blob.evolve(self)

	local cell

	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Actor = J.Actor
	local Char = J.Char
	local fire = level.blobs:get(J.Fire)
	local width = level:width()
	local area = self.area
	local cur = self.cur
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				level:setCellToWater(true, cell)
				if fire ~= nil then
					fire:clear(cell)
				end

				--fiery enemies take damage as if they are in toxic gas
				local ch = Actor.findChar(cell)
				if ch ~= nil and not ch:isImmune(Class.of(self)) and Char.hasProp(ch, Char.Property.FIERY) then
					ch:damage(1 + Dungeon.scalingDepth() // 5, self)
				end
			end
			j += 1
		end
		i += 1
	end
end

function StormCloud:use(emitter: any)
	Blob.use(self, emitter)
	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.STORM), 0.4)
end

function StormCloud:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return StormCloud
