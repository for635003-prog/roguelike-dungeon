-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/blobs/SacrificialFire.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- evolve() pours from the emitter GameScene gave the blob through use(), as the original does: it
-- runs only in a game with a scene up.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Blob = J.Blob
local SacrificialFire = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.SacrificialFire", Blob)

function SacrificialFire:init()
	Blob.init(self)

	self.curEmitter = nil :: any

	--acts after mobs, so they can get marked as they move
	self._actPriority = J.Actor.MOB_PRIO - 1

	--Can spawn extra mobs to make sacrificing less tedious
	-- The limit is to prevent farming
	self.bonusSpawns = 3

	self.prize = nil :: any
end

function SacrificialFire:landmark(): any
	return J.Notes.Landmark.SACRIFICIAL_FIRE
end

function SacrificialFire:evolve()
	local Dungeon = J.Dungeon
	local level = Dungeon.level
	local Actor = J.Actor
	local Buff = J.Buff
	local Marked = SacrificialFire.Marked
	local NEIGHBOURS9 = J.PathFinder.NEIGHBOURS9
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

				if off[cell] > 0 then
					for _, k in NEIGHBOURS9 do
						local ch = Actor.findChar(cell + k)
						if ch ~= nil then
							if level.heroFOV[cell + k] and ch:buff(Marked) == nil then
								J.CellEmitter.get(cell + k):burst(J.SacrificialParticle.FACTORY, 5)
							end
							Buff.prolong(ch, Marked, Marked.DURATION)
						end
					end

					if off[cell] > 0 and level.visited[cell] then
						if level:mobCount() == 0 and self.bonusSpawns > 0 then
							if level:spawnMob(4) then
								self.bonusSpawns -= 1
							end
						end
					end
				end
			end
			j += 1
		end
		i += 1
	end

	--a bit brittle, assumes only one tile of sacrificial fire can exist per floor
	local max = 6 + Dungeon.depth * 4
	self.curEmitter:pour(J.SacrificialParticle.FACTORY, f32(f32(0.01) + f32(f32(self.volume / max) * f32(0.09))))
end

function SacrificialFire:use(emitter: any)
	Blob.use(self, emitter)
	self.curEmitter = emitter

	--a bit brittle, assumes only one tile of sacrificial fire can exist per floor
	local max = 6 + J.Dungeon.depth * 4
	self.curEmitter:pour(J.SacrificialParticle.FACTORY, f32(f32(0.01) + f32(f32(self.volume / max) * f32(0.09))))
end

function SacrificialFire:tileDesc(): string?
	return J.Messages.get(self, "desc")
end

local BONUS_SPAWNS = "bonus_spawns"
local PRIZE = "prize"

function SacrificialFire:storeInBundle(bundle: any)
	Blob.storeInBundle(self, bundle)
	bundle:put(BONUS_SPAWNS, self.bonusSpawns)
	bundle:put(PRIZE, self.prize)
end

function SacrificialFire:restoreFromBundle(bundle: any)
	Blob.restoreFromBundle(self, bundle)
	self.bonusSpawns = bundle:getInt(BONUS_SPAWNS)
	if bundle:contains(PRIZE) then
		self.prize = bundle:get(PRIZE)
	end
end

function SacrificialFire:setPrize(prize: any)
	self.prize = prize
end

function SacrificialFire:sacrifice(ch: any)
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	local GLog = J.GLog
	local NEIGHBOURS9 = J.PathFinder.NEIGHBOURS9
	local CellEmitter = J.CellEmitter
	local SacrificialParticle = J.SacrificialParticle
	local Sample = J.Sample

	local firePos = -1
	for _, i in NEIGHBOURS9 do
		if self.volume > 0 and self.cur[ch.pos + i] > 0 then
			firePos = ch.pos + i
			break
		end
	end

	if firePos ~= -1 then
		local exp = 0
		if Class.isA(ch, J.Mob) then
			--same rates as used in wand of corruption, except for swarms
			if Class.isA(ch, J.Statue) or Class.isA(ch, J.Mimic) then
				exp = 1 + Dungeon.depth
			elseif Class.isA(ch, J.Piranha) or Class.isA(ch, J.Bee) then
				exp = 1 + Dungeon.depth // 2
			elseif Class.isA(ch, J.Wraith) then
				exp = 1 + Dungeon.depth // 3
			elseif Class.isA(ch, J.Swarm) and ch.EXP == 0 then
				--give 1 exp for child swarms, instead of 0
				exp = 1
			elseif ch.EXP > 0 then
				exp = 1 + ch.EXP
			end
			exp *= J.Random.IntRange(2, 3)
		elseif Class.isA(ch, J.Hero) then
			exp = 1000000 --always enough to activate the reward, if you can somehow get it
			J.Badges.validateDeathFromSacrifice()
		end

		if exp > 0 then
			local volumeLeft = self.cur[firePos] - exp
			if volumeLeft > 0 then
				self.cur[firePos] -= exp
				self.volume -= exp
				self.bonusSpawns += 1
				CellEmitter.get(firePos):burst(SacrificialParticle.FACTORY, 20)
				Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
				GLog.w(Messages.get(SacrificialFire, "worthy"))
			else
				self:clear(firePos)
				if self.volume <= 0 then
					J.Notes.remove(self:landmark())
				end

				for _, i in NEIGHBOURS9 do
					CellEmitter.get(firePos + i):burst(SacrificialParticle.FACTORY, 20)
				end
				Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
				Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
				Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
				GLog.w(Messages.get(SacrificialFire, "reward"))
				if self.prize ~= nil then
					Dungeon.level:drop(self.prize, firePos).sprite:drop()
				else
					Dungeon.level:drop(J.SacrificeRoom.prize(Dungeon.level), firePos).sprite:drop()
				end
			end
		else
			GLog.w(Messages.get(SacrificialFire, "unworthy"))
		end
	end
end

local FlavourBuff = J.FlavourBuff
local Marked = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.blobs.SacrificialFire$Marked", FlavourBuff)
SacrificialFire.Marked = Marked

Marked.DURATION = 2

function Marked:detach(cl: any?)
	if cl ~= nil then
		-- the static Buff.detach(target, cl), reached through this class
		FlavourBuff.detach(self, cl)
		return
	end
	if not self.target:isAlive() then
		local fire = J.Dungeon.level.blobs:get(SacrificialFire)
		if fire ~= nil then
			fire:sacrifice(self.target)
		end
	end
	FlavourBuff.detach(self)
end

return SacrificialFire
