-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/SpectralNecromancer.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Checked by tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Necromancer = J.Necromancer
local SpectralNecromancer =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.SpectralNecromancer", Necromancer)

function SpectralNecromancer:init()
	Necromancer.init(self)
	self.spriteClass = J.SpectralNecromancerSprite

	self.wraithIDs = Class.make(J.ArrayList)
end

function SpectralNecromancer:act(): boolean
	if self.summoning and self.state ~= self.HUNTING then
		self.summoning = false
		if Class.isA(self.sprite, J.SpectralNecromancerSprite) then
			self.sprite:cancelSummoning()
		end
	end
	return Necromancer.act(self)
end

function SpectralNecromancer:rollToDropLoot()
	local Dungeon = J.Dungeon
	if Dungeon.hero.lvl > self.maxLvl + 2 then
		return
	end

	Necromancer.rollToDropLoot(self)

	local ofs
	repeat
		ofs = J.PathFinder.NEIGHBOURS8[J.Random.Int(8)]
	until not (Dungeon.level.solid[self.pos + ofs] and not Dungeon.level.passable[self.pos + ofs])
	Dungeon.level:drop(Class.make(J.ScrollOfRemoveCurse), self.pos + ofs).sprite:drop(self.pos)
end

function SpectralNecromancer:die(cause: any)
	local Wraith = J.Wraith
	for _, ID in self.wraithIDs do
		local a = J.Actor.findById(ID)
		if Class.isA(a, Wraith) and a.alignment == self.alignment then
			a:die(nil)
		end
	end

	Necromancer.die(self, cause)
end

local WRAITH_IDS = "wraith_ids"

function SpectralNecromancer:storeInBundle(bundle: any)
	Necromancer.storeInBundle(self, bundle)
	local wraithIDArr = J.JArray.new(self.wraithIDs:size(), 0)
	local i = 0
	for _, val in self.wraithIDs do
		wraithIDArr[i] = val
		i += 1
	end
	bundle:put(WRAITH_IDS, wraithIDArr)
end

function SpectralNecromancer:restoreFromBundle(bundle: any)
	Necromancer.restoreFromBundle(self, bundle)
	self.wraithIDs:clear()
	for _, i in bundle:getIntArray(WRAITH_IDS) do
		self.wraithIDs:add(i)
	end
end

function SpectralNecromancer:summonMinion()
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	local Property = Char.Property
	local level = Dungeon.level
	if Actor.findChar(self.summoningPos) ~= nil then
		local pushPos = self.pos
		for _, c in J.PathFinder.NEIGHBOURS8 do
			if
				Actor.findChar(self.summoningPos + c) == nil
				and level.passable[self.summoningPos + c]
				and (level.openSpace[self.summoningPos + c] or not Char.hasProp(
					Actor.findChar(self.summoningPos),
					Property.LARGE
				))
				and level:trueDistance(self.pos, self.summoningPos + c) > level:trueDistance(self.pos, pushPos)
			then
				pushPos = self.summoningPos + c
			end
		end

		--no push if char is immovable
		if Char.hasProp(Actor.findChar(self.summoningPos), Property.IMMOVABLE) then
			pushPos = self.pos
		end

		--push enemy, or wait a turn if there is no valid pushing position
		if pushPos ~= self.pos then
			local ch = Actor.findChar(self.summoningPos)
			Actor.add(Class.make(J.Pushing, ch, ch.pos, pushPos))

			ch.pos = pushPos
			level:occupyCell(ch)
		else
			local blocker = Actor.findChar(self.summoningPos)
			if blocker.alignment ~= self.alignment then
				blocker:damage(J.Random.NormalIntRange(2, 10), Class.make(Necromancer.SummoningBlockDamage))
				if blocker == Dungeon.hero and not blocker:isAlive() then
					J.Badges.validateDeathFromEnemyMagic()
					Dungeon.fail(self)
					local Messages = J.Messages
					J.GLog.n(Messages.capitalize(Messages.get(Char, "kill", self:name())))
				end
			end

			self:spend(Actor.TICK)
			return
		end
	end

	self.firstSummon = false
	self.summoning = false

	local Wraith = J.Wraith
	local wraith = Wraith.spawnAt(self.summoningPos, Wraith)
	if wraith == nil then
		self:spend(Actor.TICK)
		return
	end
	wraith:adjustStats(4)
	level:occupyCell(wraith)
	self.sprite:finishSummoning()

	for _, b in self:buffs() do
		if b.revivePersists then
			J.Buff.affect(wraith, Class.of(b))
		end
	end
	self.wraithIDs:add(wraith:id())
end

return SpectralNecromancer
