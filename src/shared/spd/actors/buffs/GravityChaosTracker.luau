-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/GravityChaosTracker.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local GravityChaosTracker = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.GravityChaosTracker", Buff)

function GravityChaosTracker:init()
	Buff.init(self)
	self._actPriority = J.Actor.BUFF_PRIO - 10 --acts after other buffs

	--lasts an average of 100 turns, with high variance
	self.left = J.Random.NormalIntRange(30, 70)
	self.positiveOnly = false

	self.idx = 0

	--used when tracking characters blocked by other characters
	self.blocked = Class.make(J.ArrayList)
end

function GravityChaosTracker:icon(): number
	return J.BuffIndicator.VERTIGO
end

function GravityChaosTracker:tintIcon(icon: any)
	if self.positiveOnly then
		icon:hardlight(0, 1, 0)
	else
		icon:hardlight(1, 0, 0)
	end
end

local function finishTurn(self: any)
	local Random = J.Random
	self.left -= 1
	if self.left <= 0 then
		J.GLog.w(J.Messages.get(J.CursedWand, "gravity_end"))
		J.Sample.INSTANCE:play(J.Assets.Sounds.DEGRADE)
		self:detach()
	else
		self:spend(Random.IntRange(1, 3))
	end
end

function GravityChaosTracker:act(): boolean
	local Actor = J.Actor
	local Ballistica = J.Ballistica
	local PathFinder = J.PathFinder
	local Hero = J.Hero

	--wait until all sprites have finished moving
	for _, ch in Actor.chars() do
		if ch.sprite.isMoving then
			ch.sprite:wait()
		end
	end

	if not self.blocked:isEmpty() then
		local blockedremoved = false
		for _, ch in self.blocked:toArray() do
			local path =
				Class.make(Ballistica, ch.pos, ch.pos + PathFinder.NEIGHBOURS8[self.idx], Ballistica.MAGIC_BOLT)
			if not (path.dist == 1 and Actor.findChar(path.collisionPos) ~= nil) then
				if Class.isA(ch, Hero) then
					ch:interrupt()
				end
				J.WandOfBlastWave.throwChar(ch, path, 3, false, false, self)
				self.blocked:remove(ch)
				blockedremoved = true
			end
		end
		if not blockedremoved or self.blocked:isEmpty() then
			self.blocked:clear()
			finishTurn(self)
			return true
		else
			return true
		end
	end

	self.idx = J.Random.Int(PathFinder.NEIGHBOURS8.length)
	local Char = J.Char
	local Mob = J.Mob
	for _, ch in Actor.chars() do
		if Char.hasProp(ch, Char.Property.IMMOVABLE) or (self.positiveOnly and ch.alignment == Char.Alignment.ALLY) then
			continue
		else
			if Class.isA(ch, Mob) and ch.state == ch.SLEEPING then
				ch.state = ch.WANDERING
			end
			local path =
				Class.make(Ballistica, ch.pos, ch.pos + PathFinder.NEIGHBOURS8[self.idx], Ballistica.MAGIC_BOLT)
			if path.dist == 1 and Actor.findChar(path.collisionPos) ~= nil then
				self.blocked:add(ch)
			else
				if Class.isA(ch, Hero) then
					ch:interrupt()
				end
				J.WandOfBlastWave.throwChar(ch, path, 3, false, false, self)
			end
		end
	end

	--if anything was blocked, we don't spend here and re-act
	-- so we can try to re-push chars blocked by other chars
	if self.blocked:isEmpty() then
		finishTurn(self)
	end

	return true
end

function GravityChaosTracker:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc_intro")
	if self.positiveOnly then
		desc ..= " " .. Messages.get(self, "desc_positive")
	end
	desc ..= "\n\n" .. Messages.get(self, "desc_duration")
	return desc
end

local LEFT = "left"
local POSITIVE_ONLY = "positive_only"

function GravityChaosTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
	bundle:put(POSITIVE_ONLY, self.positiveOnly)
end

function GravityChaosTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
	self.positiveOnly = bundle:getBoolean(POSITIVE_ONLY)
end

return GravityChaosTracker
