-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/ParalyticGas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local ParalyticGas = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.ParalyticGas", Blob)

function ParalyticGas:init()
	Blob.init(self)
	--acts after mobs, to give them a chance to resist paralysis
	self._actPriority = J.Actor.MOB_PRIO - 1
end

function ParalyticGas:evolve()
	Blob.evolve(self)

	local ch
	local cell

	local Actor = J.Actor
	local width = J.Dungeon.level:width()
	local area = self.area
	local cur = self.cur
	local i = area.left
	while i < area.right do
		local j = area.top
		while j < area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				ch = Actor.findChar(cell)
				if ch ~= nil then
					if not ch:isImmune(Class.of(self)) then
						local Paralysis = J.Paralysis
						J.Buff.prolong(ch, Paralysis, Paralysis.DURATION)
					end
				end
			end
			j += 1
		end
		i += 1
	end
end

function ParalyticGas:use(emitter: any)
	Blob.use(self, emitter)

	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.PARALYSIS), 0.4)
end

function ParalyticGas:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return ParalyticGas
