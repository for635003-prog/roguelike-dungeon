-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollExile.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Passive and Wandering (both Mob.Wandering) are `GnollExile.Passive` and
-- `GnollExile.Wandering` (docs/PORTING.md section 9, Mob's states). The private field
-- seenNotifyCooldown is a plain field. Checked against the levelgen oracle's floors (the Gnoll's
-- rare alternative) by tests/spec/levelgen.spec.luau and by tests/spec/floor_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Gnoll = J.Gnoll
local Mob = J.Mob
local GnollExile = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollExile", Gnoll)

local Passive =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollExile$Passive", Mob.Wandering))
GnollExile.Passive = Passive
local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollExile$Wandering", Mob.Wandering))
GnollExile.Wandering = Wandering

--has 2x HP, +50% other stats, and +1 reach vs. a regular gnoll scout
--in exchange, they do not aggro automatically, and drop extra loot

function GnollExile:init()
	Gnoll.init(self)
	self.spriteClass = J.GnollExileSprite

	self.PASSIVE = Class.make(Passive, self)
	self.WANDERING = Class.make(Wandering, self)
	self.state = self.PASSIVE

	self._defenseSkill = 6
	self.HT = 24
	self.HP = self.HT

	self._lootChance = 0 --see rollToDropLoot

	self.seenNotifyCooldown = 0
end

function GnollExile:damageRoll(): number
	return J.Random.NormalIntRange(1, 10)
end

function GnollExile:attackSkill(_target: any): number
	return 15
end

function GnollExile:drRoll(): number
	return Gnoll.drRoll(self) + J.Random.NormalIntRange(0, 1)
end

function GnollExile:canAttack(enemy: any): boolean
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	if Dungeon.level:adjacent(self.pos, enemy.pos) then
		return true
	end

	if Dungeon.level:distance(self.pos, enemy.pos) <= 2 then
		local passable = J.BArray.not_(Dungeon.level.solid, nil)

		for _, ch in J.Actor.chars() do
			--our own tile is always passable
			passable[ch.pos] = ch == self
		end

		PathFinder.buildDistanceMap(enemy.pos, passable, 2)

		if PathFinder.distance[self.pos] <= 2 then
			return true
		end
	end

	return Gnoll.canAttack(self, enemy)
end

function GnollExile:rollToDropLoot()
	local Dungeon = J.Dungeon
	local Generator = J.Generator
	local Random = J.Random
	Gnoll.rollToDropLoot(self)

	if Dungeon.hero.lvl > self.maxLvl + 2 then
		return
	end

	--drops 2 or 3 random items
	local items = Class.make(J.ArrayList)
	items:add(Generator.randomUsingDefaults())
	items:add(Generator.randomUsingDefaults())
	if Random.Int(2) == 0 then
		items:add(Generator.randomUsingDefaults())
	end

	for _, item in items do
		local ofs
		repeat
			ofs = J.PathFinder.NEIGHBOURS9[Random.Int(9)]
		until not (Dungeon.level.solid[self.pos + ofs] and not Dungeon.level.passable[self.pos + ofs])
		Dungeon.level:drop(item, self.pos + ofs).sprite:drop(self.pos)
	end
end

function GnollExile:beckon(cell: number)
	if self.state ~= self.PASSIVE then
		Gnoll.beckon(self, cell)

	--still attracts if passive, but doesn't remove passive state
	--also limited in how often they can be guided to the hero this way (shares a variable)
	elseif self.seenNotifyCooldown <= 0 then
		self.target = cell
	end
end

function GnollExile:description(): string
	local desc = Gnoll.description(self)
	if self.state == self.PASSIVE then
		desc ..= "\n\n" .. J.Messages.get(self, "desc_passive")
	else
		desc ..= "\n\n" .. J.Messages.get(self, "desc_aggro")
	end
	return desc
end

GnollExile.SEEN_NOTIF_CD = "seen_notif_cd"

function GnollExile:storeInBundle(bundle: any)
	Gnoll.storeInBundle(self, bundle)
	bundle:put(GnollExile.SEEN_NOTIF_CD, self.seenNotifyCooldown)
end

function GnollExile:restoreFromBundle(bundle: any)
	Gnoll.restoreFromBundle(self, bundle)
	self.seenNotifyCooldown = bundle:getInt(GnollExile.SEEN_NOTIF_CD)
end

-- ---------- GnollExile.Passive (private): gnoll exiles wander around while passive ----------

function Passive:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages

	for _, b in mob:buffs() do
		if b.type == J.Buff.buffType.NEGATIVE then
			--swap to aggro if we've been debuffed
			mob.state = mob.WANDERING
			return true
		end
	end

	if mob.fieldOfView[Dungeon.hero.pos] and Dungeon.level.heroFOV[mob.pos] then
		if mob.seenNotifyCooldown <= 0 then
			GLog.p(Messages.get(GnollExile, "seen_passive"))
		end
		mob.seenNotifyCooldown = 30
	else
		mob.seenNotifyCooldown -= 1
	end

	if enemyInFOV and justAlerted then
		if Dungeon.level.heroFOV[mob.pos] then
			GLog.w(Messages.get(GnollExile, "seen_aggro"))
		end
		return self:noticeEnemy()
	else
		return self:continueWandering()
	end
end

-- ---------- GnollExile.Wandering (private): with a warning that the exile is aggroed ----------

function Wandering:noticeEnemy(): boolean
	J.GLog.w(J.Messages.get(GnollExile, "seen_aggro"))
	return Mob.Wandering.noticeEnemy(self)
end

return GnollExile
