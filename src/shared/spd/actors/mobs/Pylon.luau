-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Pylon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its sprite() is Mob's sprite_() (Mob.luau's header); the private shockChar is a
-- local function. Checked against the compiled original by tests/spec/caves_boss.spec.luau and the
-- floor-15 dumps of tools/oracle/levelgen.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Pylon = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Pylon", Mob)

function Pylon:init()
	Mob.init(self)
	local Property = J.Char.Property
	self.spriteClass = J.PylonSprite

	self.HT = if J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 80 else 50
	self.HP = self.HT

	self.maxLvl = -2

	self._properties:add(Property.MINIBOSS)
	self._properties:add(Property.BOSS_MINION)
	self._properties:add(Property.INORGANIC)
	self._properties:add(Property.ELECTRIC)
	self._properties:add(Property.IMMOVABLE)
	self._properties:add(Property.STATIC)

	self.state = self.PASSIVE
	self.alignment = J.Char.Alignment.NEUTRAL

	self.targetNeighbor = J.Random.Int(8)
end

-- private void shockChar(Char ch)
local function shockChar(ch: any)
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	if ch ~= nil and not Class.isA(ch, J.DM300) then
		ch.sprite:flash()
		ch:damage(J.Random.NormalIntRange(10, 20), Class.make(J.Electricity))

		if ch == Dungeon.hero then
			Statistics.qualifiedForBossChallengeBadge = false
			Statistics.bossScores[2] -= 100
			if not ch:isAlive() then
				Dungeon.fail(J.DM300)
				J.GLog.n(J.Messages.get(J.Electricity, "ondeath"))
			end
		end
	end
end

function Pylon:act(): boolean
	local Dungeon, PathFinder, Challenges = J.Dungeon, J.PathFinder, J.Challenges
	local Alignment = J.Char.Alignment
	local TICK = J.Actor.TICK

	--char logic
	if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
		self.fieldOfView = J.JArray.new(Dungeon.level:length(), false)
	end
	Dungeon.level:updateFieldOfView(self, self.fieldOfView)

	self:throwItems()

	self.sprite:hideAlert()
	self.sprite:hideLost()

	--mob logic
	self.enemy = self:chooseEnemy()

	self.enemySeen = self.enemy ~= nil
		and self.enemy:isAlive()
		and self.fieldOfView[self.enemy.pos]
		and self.enemy.invisible <= 0
	--end of char/mob logic

	if self.alignment == Alignment.NEUTRAL then
		self:spend(TICK)
		return true
	end

	local shockCells = Class.make(J.ArrayList)

	local CIRCLE8 = PathFinder.CIRCLE8
	shockCells:add(self.pos + CIRCLE8[self.targetNeighbor])

	if Dungeon.isChallenged(Challenges.STRONGER_BOSSES) then
		shockCells:add(self.pos + CIRCLE8[(self.targetNeighbor + 3) % 8])
		shockCells:add(self.pos + CIRCLE8[(self.targetNeighbor + 5) % 8])
	else
		shockCells:add(self.pos + CIRCLE8[(self.targetNeighbor + 4) % 8])
	end

	self.sprite:flash()

	local visible = Dungeon.level.heroFOV[self.pos]
	for _, cell in shockCells do
		if Dungeon.level.heroFOV[cell] then
			visible = true
		end
	end

	if visible then
		for _, cell in shockCells do
			self.sprite.parent:add(
				Class.make(J.Lightning, self.sprite:center(), J.DungeonTilemap.raisedTileCenterToWorld(cell), nil)
			)
			J.CellEmitter.get(cell):burst(J.SparkParticle.FACTORY, 3)
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end

	for _, cell in shockCells do
		shockChar(J.Actor.findChar(cell))
	end

	self.targetNeighbor = (self.targetNeighbor + 1) % 8

	self:spend(TICK)

	return true
end

function Pylon:activate()
	self.alignment = J.Char.Alignment.ENEMY
	self.state = self.HUNTING --so allies know to attack it
	self.sprite:activate()
end

function Pylon:sprite_(): any
	local p = Mob.sprite_(self)
	if self.alignment ~= J.Char.Alignment.NEUTRAL then
		p:activate()
	end
	return p
end

function Pylon:beckon(_cell: number)
	--do nothing
end

function Pylon:description(): string
	if self.alignment == J.Char.Alignment.NEUTRAL then
		return J.Messages.get(self, "desc_inactive")
	else
		return J.Messages.get(self, "desc_active")
	end
end

function Pylon:interact(_c: any): boolean
	return true
end

function Pylon:add(buff: any): boolean
	--immune to all buffs/debuffs when inactive
	if self.alignment ~= J.Char.Alignment.NEUTRAL then
		return Mob.add(self, buff)
	end
	return false
end

function Pylon:isInvulnerable(effect: any): boolean
	--immune to damage when inactive
	return self.alignment == J.Char.Alignment.NEUTRAL or Mob.isInvulnerable(self, effect)
end

function Pylon:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	if dmg >= 15 then
		--takes 15/16/17/18/19/20 dmg at 15/17/20/24/29/36 incoming dmg
		dmg = 14 + Jm.toInt(math.sqrt(8 * (dmg - 14) + 1) - 1) // 2
	end

	local lock = Dungeon.hero:buff(J.LockedFloor)
	if lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
		if Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then
			lock:addTime(f32(dmg / 2))
		else
			lock:addTime(dmg)
		end
	end
	Mob.damage(self, dmg, src)
end

function Pylon:die(cause: any)
	Mob.die(self, cause)
	J.Dungeon.level:eliminatePylon()
end

local ALIGNMENT = "alignment"
local TARGET_NEIGHBOUR = "target_neighbour"

function Pylon:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(ALIGNMENT, self.alignment)
	bundle:put(TARGET_NEIGHBOUR, self.targetNeighbor)
end

function Pylon:restoreFromBundle(bundle: any)
	self.alignment = bundle:getEnum(ALIGNMENT, J.Char.Alignment)
	Mob.restoreFromBundle(self, bundle)
	self.targetNeighbor = bundle:getInt(TARGET_NEIGHBOUR)
end

return Pylon
