-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/RockfallTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trap = J.Trap
local RockfallTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.RockfallTrap", Trap)

function RockfallTrap:init()
	Trap.init(self)
	self.color = Trap.GREY
	self.shape = Trap.DIAMOND

	self.canBeHidden = false
	self.avoidsClosedSpaces = true
end

function RockfallTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Buff = J.Buff
	local PathFinder = J.PathFinder

	local rockCells = Class.make(J.ArrayList)

	--determines if the trap is actually in the world, or if it is being spawned for its effect
	local onGround = Dungeon.level.traps:get(self.pos) == self
	local r = nil
	if Class.isA(Dungeon.level, J.RegularLevel) then
		r = Dungeon.level:room(self.pos)
	end

	if onGround and r ~= nil then
		local cell
		for _, p in r:getPoints() do
			cell = Dungeon.level:pointToCell(p)
			if not Dungeon.level.solid[cell] then
				rockCells:add(cell)
			end
		end

	--if we don't have a room, then just do 5x5
	else
		PathFinder.buildDistanceMap(self.pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
		for i = 0, PathFinder.distance.length - 1 do
			if PathFinder.distance[i] < Jm.INT_MAX then
				rockCells:add(i)
			end
		end
	end

	local seen = false
	for _, cell in rockCells do
		if Dungeon.level.heroFOV[cell] then
			local Speck = J.Speck
			J.CellEmitter.get(cell - Dungeon.level:width()):start(Speck.factory(Speck.ROCK), Jm.f32(0.07), 10)
			seen = true
		end

		local ch = Actor.findChar(cell)

		if ch ~= nil and ch:isAlive() then
			if Class.isA(ch, J.Mob) then
				local HazardAssistTracker = Trap.HazardAssistTracker
				Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
			end
			local damage = J.Random.NormalIntRange(5 + self:scalingDepth(), 10 + self:scalingDepth() * 2)
			damage -= ch:drRoll()
			ch:damage(math.max(damage, 0), self)

			if ch:isActive() then
				local Paralysis = J.Paralysis
				Buff.prolong(ch, Paralysis, Paralysis.DURATION)
			elseif not ch:isAlive() and ch == Dungeon.hero then
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(self, "ondeath"))
				if self.reclaimed then
					J.Badges.validateDeathFromFriendlyMagic()
				end
			end
		end
	end

	if seen then
		J.PixelScene.shake(3, Jm.f32(0.7))
		J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)
	end
end

return RockfallTrap
