-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/Electricity.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Blob = J.Blob
local Electricity = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.Electricity", Blob)

function Electricity:init()
	Blob.init(self)
	--acts after mobs, to give them a chance to resist paralysis
	self._actPriority = J.Actor.MOB_PRIO - 1

	self.water = nil :: any
end

-- private void spreadFromCell(int cell, int power)
local function spreadFromCell(self: any, cell: number, power: number)
	local cur = self.cur
	if cur[cell] == 0 then
		local width = J.Dungeon.level:width()
		self.area:union(cell % width, cell // width)
	end
	cur[cell] = math.max(cur[cell], power)

	for _, c in J.PathFinder.NEIGHBOURS4 do
		if self.water[cell + c] and cur[cell + c] < power then
			spreadFromCell(self, cell + c, power)
		end
	end
end

function Electricity:evolve()
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	self.water = level.water
	local cell

	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off

	--spread first..
	local i = area.left - 1
	while i <= area.right do
		local j = area.top - 1
		while j <= area.bottom do
			cell = i + j * width

			if cur[cell] > 0 then
				spreadFromCell(self, cell, cur[cell])
			end
			j += 1
		end
		i += 1
	end

	--..then decrement/shock
	local Actor = J.Actor
	local Buff = J.Buff
	i = area.left - 1
	while i <= area.right do
		local j = area.top - 1
		while j <= area.bottom do
			cell = i + j * width
			if cur[cell] > 0 then
				local ch = Actor.findChar(cell)
				if ch ~= nil and not ch:isImmune(Class.of(self)) then
					local Paralysis = J.Paralysis
					if ch:buff(Paralysis) == nil then
						Buff.prolong(ch, Paralysis, cur[cell])
					end
					if cur[cell] % 2 == 1 then
						ch:damage(Jm.round(J.Random.Float(f32(2 + f32(Dungeon.scalingDepth() / 5)))), self)
						if not ch:isAlive() and ch == Dungeon.hero then
							Dungeon.fail(self)
							J.GLog.n(J.Messages.get(self, "ondeath"))
						end
					end
				end

				local h = level.heaps:get(cell)
				if h ~= nil then
					local toShock = h:peek()
					-- the original's two branches (a Wand, a MagesStaff) that do the same
					-- selene: allow(if_same_then_else)
					if Class.isA(toShock, J.Wand) then
						toShock:gainCharge(f32(0.333))
					elseif Class.isA(toShock, J.MagesStaff) then
						toShock:gainCharge(f32(0.333))
					end
				end

				off[cell] = cur[cell] - 1
				self.volume += off[cell]
			else
				off[cell] = 0
			end
			j += 1
		end
		i += 1
	end
end

function Electricity:use(emitter: any)
	Blob.use(self, emitter)
	emitter:start(J.SparkParticle.FACTORY, 0.05, 0)
end

function Electricity:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

return Electricity
