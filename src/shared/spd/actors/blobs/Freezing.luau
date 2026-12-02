-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Freezing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Blob = J.Blob
local Freezing = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Freezing", Blob)

function Freezing:evolve()
	local cell

	local level = J.Dungeon.level
	local fire = level.blobs:get(J.Fire)

	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.left - 1
	while i <= area.right do
		local j = area.top - 1
		while j <= area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				if fire ~= nil and fire.volume > 0 and fire.cur[cell] > 0 then
					fire:clear(cell)
					cur[cell] = 0
					off[cell] = 0
				else
					Freezing.freeze(cell)

					off[cell] = cur[cell] - 1
					self.volume += off[cell]
				end
			else
				off[cell] = 0
			end
			j += 1
		end
		i += 1
	end
end

function Freezing.freeze(cell: number)
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local ch = J.Actor.findChar(cell)
	if ch ~= nil and not ch:isImmune(Freezing) then
		local Frost = J.Frost
		if ch:buff(Frost) ~= nil then
			Buff.affect(ch, Frost, 2)
		else
			local Chill = J.Chill
			local chill = ch:buff(Chill)
			local turnsToAdd = if Dungeon.level.water[cell] then 5 else 3
			if chill ~= nil then
				local chillToCap = f32(Chill.DURATION - chill:cooldown())
				chillToCap = f32(chillToCap / ch:resist(Chill)) --account for resistance to chill
				turnsToAdd = math.min(turnsToAdd, chillToCap)
			end
			if turnsToAdd > 0 then
				Buff.affect(ch, Chill, turnsToAdd)
			end
			if chill ~= nil and chill:cooldown() >= Chill.DURATION and not ch:isImmune(Frost) then
				Buff.affect(ch, Frost, Frost.DURATION)
			end
		end
	end

	local heap = Dungeon.level.heaps:get(cell)
	if heap ~= nil then
		heap:freeze()
	end
end

function Freezing:use(emitter: any)
	Blob.use(self, emitter)
	emitter:start(J.SnowParticle.FACTORY, 0.05, 0)
end

function Freezing:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

--legacy functionality from before this was a proper blob. Returns true if this cell is visible
function Freezing.affect(cell: number): boolean
	local Dungeon = J.Dungeon
	local Buff = J.Buff
	local ch = J.Actor.findChar(cell)
	if ch ~= nil then
		local Frost = J.Frost
		if Dungeon.level.water[ch.pos] then
			Buff.prolong(ch, Frost, f32(Frost.DURATION * 3))
		else
			Buff.prolong(ch, Frost, Frost.DURATION)
		end
	end

	local fire = Dungeon.level.blobs:get(J.Fire)
	if fire ~= nil and fire.volume > 0 then
		fire:clear(cell)
	end

	local eternalFire = Dungeon.level.blobs:get(J.MagicalFireRoom.EternalFire)
	if eternalFire ~= nil and eternalFire.volume > 0 then
		eternalFire:clear(cell)
	end

	local heap = Dungeon.level.heaps:get(cell)
	if heap ~= nil then
		heap:freeze()
	end

	if Dungeon.level.heroFOV[cell] then
		J.CellEmitter.get(cell):start(J.SnowParticle.FACTORY, 0.2, 6)
		return true
	else
		return false
	end
end

return Freezing
