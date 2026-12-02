-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfChallenge.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local ExoticScroll = J.ExoticScroll
local ScrollOfChallenge =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfChallenge", ExoticScroll)

function ScrollOfChallenge:init()
	ExoticScroll.init(self)
	self.icon = J.ItemSpriteSheet.Icons.SCROLL_CHALLENGE
end

function ScrollOfChallenge:doRead()
	local curUser = J.Item.curUser
	local Dungeon = J.Dungeon

	self:detach(curUser.belongings.backpack)

	for _, mob in Dungeon.level.mobs:toArray() do
		mob:beckon(curUser.pos)
	end

	J.Buff.affect(curUser, ScrollOfChallenge.ChallengeArena):setup(curUser.pos)

	self:identify()

	local Speck = J.Speck
	curUser.sprite:centerEmitter():start(Speck.factory(Speck.SCREAM), 0.3, 3)
	J.Sample.INSTANCE:play(J.Assets.Sounds.CHALLENGE)

	self:readAnimation()
end

-- ---------- ChallengeArena ----------

local Buff = J.Buff
local ChallengeArena =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.scrolls.exotic.ScrollOfChallenge$ChallengeArena", Buff)
ScrollOfChallenge.ChallengeArena = ChallengeArena

local DURATION = 100

function ChallengeArena:init()
	Buff.init(self)
	self.arenaPositions = Class.make(J.ArrayList)
	self.arenaEmitters = Class.make(J.ArrayList)

	self.left = 0

	self.type = Buff.buffType.POSITIVE
end

function ChallengeArena:icon(): number
	return J.BuffIndicator.ARMOR
end

function ChallengeArena:tintIcon(icon: any)
	icon:hardlight(1, 0, 0)
end

function ChallengeArena:iconFadePercent(): number
	return math.max(0, f32(f32(DURATION - self.left) / DURATION))
end

function ChallengeArena:iconTextDisplay(): string
	return tostring(self.left)
end

function ChallengeArena:desc(): string
	return J.Messages.get(self, "desc", self.left)
end

function ChallengeArena:setup(pos: number)
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder

	local dist
	if Dungeon.depth == 5 or Dungeon.depth == 10 or Dungeon.depth == 20 then
		dist = 1 --smaller boss arenas
	else
		local visibleCells = J.JArray.new(Dungeon.level:length(), false)
		local c = Dungeon.level:cellToPoint(pos)
		J.ShadowCaster.castShadow(c.x, c.y, Dungeon.level:width(), visibleCells, Dungeon.level.losBlocking, 8)
		local count = 0
		for _, b in visibleCells do
			if b then
				count += 1
			end
		end

		if count < 30 then
			dist = 1
		elseif count >= 100 then
			dist = 3
		else
			dist = 2
		end
	end

	PathFinder.buildDistanceMap(pos, J.BArray.or_(Dungeon.level.passable, Dungeon.level.avoid, nil), dist)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX and not self.arenaPositions:contains(i) then
			self.arenaPositions:add(i)
		end
	end
	if self.target ~= nil then
		self:fx(false)
		self:fx(true)
	end

	self.left = DURATION
end

function ChallengeArena:extend(duration: number)
	self.left = Jm.toInt(self.left + duration)
end

function ChallengeArena:act(): boolean
	if not self.arenaPositions:contains(self.target.pos) then
		self:detach()
	end

	self.left -= 1
	J.BuffIndicator.refreshHero()
	if self.left <= 0 then
		self:detach()
	end

	self:spend(J.Actor.TICK)
	return true
end

function ChallengeArena:fx(on: boolean)
	if on then
		for _, i in self.arenaPositions do
			local e = J.CellEmitter.get(i)
			e:pour(J.ChallengeParticle.FACTORY, 0.05)
			self.arenaEmitters:add(e)
		end
	else
		for _, e in self.arenaEmitters do
			e.on = false
		end
		self.arenaEmitters:clear()
	end
end

local ARENA_POSITIONS = "arena_positions"
local LEFT = "left"

function ChallengeArena:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)

	local values = J.JArray.new(self.arenaPositions:size(), 0)
	for i = 0, values.length - 1 do
		values[i] = self.arenaPositions:get(i)
	end
	bundle:put(ARENA_POSITIONS, values)

	bundle:put(LEFT, self.left)
end

function ChallengeArena:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	local values = bundle:getIntArray(ARENA_POSITIONS)
	for _, value in values do
		self.arenaPositions:add(value)
	end

	self.left = bundle:getInt(LEFT)
end

return ScrollOfChallenge
