-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/PitfallTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- PitfallTrap.DelayedPit is here as a nested class.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local PitfallTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.PitfallTrap", Trap)

function PitfallTrap:init()
	Trap.init(self)
	self.color = Trap.RED
	self.shape = Trap.DIAMOND
end

function PitfallTrap:activate()
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages

	if Dungeon.bossLevel() or Dungeon.depth > 25 or Dungeon.branch ~= 0 then
		GLog.w(Messages.get(self, "no_pit"))
		return
	end

	local p = J.Buff.append(Dungeon.hero, PitfallTrap.DelayedPit, 1)
	p.depth = Dungeon.depth
	p.branch = Dungeon.branch

	local positions = Class.make(J.ArrayList)
	for _, i in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[self.pos + i] or Dungeon.level.passable[self.pos + i] then
			J.CellEmitter.floor(self.pos + i):burst(J.PitfallParticle.FACTORY4, 8)
			positions:add(self.pos + i)
		end
	end
	p:setPositions(positions)

	if self.pos == Dungeon.hero.pos then
		GLog.n(Messages.get(self, "triggered_hero"))
	elseif Dungeon.level.heroFOV[self.pos] then
		GLog.n(Messages.get(self, "triggered"))
	end
end

local FlavourBuff = J.FlavourBuff
local DelayedPit =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.PitfallTrap$DelayedPit", FlavourBuff)
PitfallTrap.DelayedPit = DelayedPit

function DelayedPit:init()
	FlavourBuff.init(self)
	self.revivePersists = true

	self.positions = J.JArray.new(0, 0)
	self.depth = 0
	self.branch = 0

	self.ignoreAllies = false
end

function DelayedPit:act(): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Chasm = J.Chasm
	local Heap = J.Heap

	local herofell = false
	if self.depth == Dungeon.depth and self.branch == Dungeon.branch and self.positions ~= nil then
		for _, cell in self.positions do
			if
				not Dungeon.level:insideMap(cell) or (Dungeon.level.solid[cell] and not Dungeon.level.passable[cell])
			then
				continue
			end

			J.CellEmitter.floor(cell):burst(J.PitfallParticle.FACTORY8, 12)

			local ch = Actor.findChar(cell)
			--don't trigger on flying chars, or immovable neutral chars
			if
				ch ~= nil
				and not ch.flying
				and not (ch.alignment == Char.Alignment.NEUTRAL and Char.hasProp(ch, Char.Property.IMMOVABLE))
				and not (ch.alignment == Char.Alignment.ALLY and self.ignoreAllies)
			then
				if ch == Dungeon.hero then
					herofell = true
				else
					Chasm.mobFall(ch)
				end
			end

			local heap = Dungeon.level.heaps:get(cell)
			if
				heap ~= nil
				and not self.ignoreAllies
				and heap.type ~= Heap.Type.FOR_SALE
				and heap.type ~= Heap.Type.LOCKED_CHEST
				and heap.type ~= Heap.Type.CRYSTAL_CHEST
			then
				for _, item in heap.items do
					Dungeon.dropToChasm(item)
				end
				heap.sprite:kill()
				J.GameScene.discard(heap)
				heap.sprite:drop()
				Dungeon.level.heaps:remove(cell)
			end
		end
	end

	--process hero falling last
	if herofell then
		Chasm.heroFall(Dungeon.hero.pos)
	end

	self:detach()
	return not herofell
end

function DelayedPit:setPositions(positions: any)
	self.positions = J.JArray.new(positions:size(), 0)
	for i = 0, self.positions.length - 1 do
		self.positions[i] = positions:get(i)
	end
end

local POSITIONS = "positions"
local DEPTH = "depth"
local BRANCH = "branch"
local IGNORE_ALLIES = "ignore_allies"

function DelayedPit:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(POSITIONS, self.positions)
	bundle:put(DEPTH, self.depth)
	bundle:put(BRANCH, self.branch)
	bundle:put(IGNORE_ALLIES, self.ignoreAllies)
end

function DelayedPit:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.positions = bundle:getIntArray(POSITIONS)
	self.depth = bundle:getInt(DEPTH)
	self.branch = bundle:getInt(BRANCH)
	self.ignoreAllies = bundle:getBoolean(IGNORE_ALLIES)
end

return PitfallTrap
