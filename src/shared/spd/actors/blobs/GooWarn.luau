-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/GooWarn.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Overrides the instance seed(level, cell, amount), which is `seed_` here (see Blob).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Blob = J.Blob
local GooWarn = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.GooWarn", Blob)

--cosmetic blob, previously used for Goo's pump up attack (that's now handled by Goo's sprite)
-- as of v3.3.4 it's not longer used by arcane bomb either

function GooWarn:init()
	Blob.init(self)
	--this one needs to act just before the Goo
	self._actPriority = J.Actor.MOB_PRIO + 1

	self.pos = 0
end

function GooWarn:evolve()
	local cell

	local width = J.Dungeon.level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			off[cell] = if cur[cell] > 0 then cur[cell] - 1 else 0

			if off[cell] > 0 then
				self.volume += off[cell]
			end
			j += 1
		end
		i += 1
	end
end

--to prevent multiple arcane bombs from visually stacking their effects
function GooWarn:seed_(level: any, cell: number, amount: number)
	if self.cur == nil then
		self.cur = JArray.new(level:length(), 0)
	end
	if self.off == nil then
		self.off = JArray.new(self.cur.length, 0)
	end

	local toAdd = amount - self.cur[cell]
	if toAdd > 0 then
		self.cur[cell] += toAdd
		self.volume += toAdd
	end

	self.area:union(cell % level:width(), cell // level:width())
end

function GooWarn:use(emitter: any)
	Blob.use(self, emitter)
	emitter:pour(J.GooSprite.GooParticle.FACTORY, 0.03)
end

function GooWarn:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return GooWarn
