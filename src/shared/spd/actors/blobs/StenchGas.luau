-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/StenchGas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Blob = J.Blob
local StenchGas = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.StenchGas", Blob)

function StenchGas:evolve()
	Blob.evolve(self)

	local ch
	local cell

	local Dungeon = J.Dungeon
	local FetidRat = J.FetidRat
	local fetidRatSpawned = false
	for _, m in Dungeon.level.mobs do
		if Class.isA(m, FetidRat) then
			fetidRatSpawned = true
			break
		end
	end

	local Actor = J.Actor
	local width = Dungeon.level:width()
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
						if ch == Dungeon.hero and ch:buff(Paralysis) == nil and fetidRatSpawned then
							local questScores = J.Statistics.questScores
							questScores[0] -= 100
						end
						J.Buff.prolong(ch, Paralysis, J.Jm.f32(Paralysis.DURATION / 5))
					end
				end
			end
			j += 1
		end
		i += 1
	end
end

function StenchGas:use(emitter: any)
	Blob.use(self, emitter)

	local Speck = J.Speck
	emitter:pour(Speck.factory(Speck.STENCH), 0.4)
end

function StenchGas:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return StenchGas
