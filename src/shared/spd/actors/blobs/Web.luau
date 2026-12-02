-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Web.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Overrides the instance seed(level, cell, amount), which is `seed_` here (see Blob).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local Web = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Web", Blob)

function Web:init()
	Blob.init(self)
	--acts before the hero, to ensure terrain is adjusted correctly
	self._actPriority = J.Actor.HERO_PRIO + 1
end

function Web:evolve()
	local cell

	local l = J.Dungeon.level
	local width = l:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			off[cell] = if cur[cell] > 0 then cur[cell] - 1 else 0

			self.volume += off[cell]

			if off[cell] == 0 and cur[cell] > 0 then
				self.cellsToFlagUpdate:add(cell)
			end
			j += 1
		end
		i += 1
	end
end

function Web:seed_(level: any, cell: number, amount: number)
	Blob.seed_(self, level, cell, amount)
	level:updateCellFlags(cell)
end

--affects characters as they step on it. See Level.OccupyCell and Level.PressCell
function Web.affectChar(ch: any)
	local Roots = J.Roots
	J.Buff.prolong(ch, Roots, Roots.DURATION)
end

function Web:use(emitter: any)
	Blob.use(self, emitter)

	emitter:pour(J.WebParticle.FACTORY, 0.25)
end

function Web:clear(cell: number)
	Blob.clear(self, cell)
	if self.cur == nil then
		return
	end
	J.Dungeon.level:updateCellFlags(cell)
end

function Web:fullyClear()
	Blob.fullyClear(self)
	J.Dungeon.level:buildFlagMaps()
end

function Web:onBuildFlagMaps(l: any)
	if self.volume > 0 then
		for i = 0, l:length() - 1 do
			self:onUpdateCellFlags(l, i)
		end
	end
end

function Web:onUpdateCellFlags(l: any, cell: number)
	if self.volume > 0 and self.cur[cell] > 0 then
		l.solid[cell] = true
		l.flamable[cell] = true
		--openSpace will be updated as part of updating flags in Level
	end
end

function Web:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return Web
