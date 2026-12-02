-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Eye.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested DeathGaze (`Eye.DeathGaze`, a plain marker class) and its
-- private inner Hunting (`Eye.Hunting`, holding its mob as `mob`, Mob.luau's header). Checked
-- against the compiled original by tests/spec/halls_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Eye = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Eye", Mob)

local Hunting = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Eye$Hunting", Mob.Hunting))
Eye.Hunting = Hunting

--used so resistances can differentiate between melee and magical attacks
local DeathGaze = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Eye$DeathGaze")
Eye.DeathGaze = DeathGaze

function Eye:init()
	Mob.init(self)
	self.spriteClass = J.EyeSprite

	self.HT = 100
	self.HP = self.HT
	self._defenseSkill = 20
	self.viewDistance = J.Light.DISTANCE

	self.EXP = 13
	self.maxLvl = 26

	self.flying = true

	self.HUNTING = Class.make(Hunting, self)

	self.loot = Class.make(J.Dewdrop)
	self._lootChance = 1

	self._properties:add(J.Char.Property.DEMONIC)

	self.beam = nil
	self.beamTarget = -1
	self.beamCooldown = 0
	self.beamCharged = false

	self.resistances:add(J.WandOfDisintegration)
	self.resistances:add(DeathGaze)
	self.resistances:add(J.DisintegrationTrap)
end

function Eye:damageRoll(): number
	return J.Random.NormalIntRange(20, 30)
end

function Eye:attackSkill(_target: any): number
	return 30
end

function Eye:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 10)
end

function Eye:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	if self.beamCooldown == 0 then
		local aim = Class.make(Ballistica, self.pos, enemy.pos, Ballistica.STOP_SOLID)

		if
			enemy.invisible == 0
			and not self:isCharmedBy(enemy)
			and self.fieldOfView[enemy.pos]
			and (Mob.canAttack(self, enemy) or aim:subPath(1, aim.dist):contains(enemy.pos))
		then
			self.beam = aim
			self.beamTarget = enemy.pos
			return true
		else
			--if the beam is charged, it has to attack, will aim at previous location of target.
			return self.beamCharged
		end
	else
		return Mob.canAttack(self, enemy)
	end
end

function Eye:act(): boolean
	if self.beamCharged and self.state ~= self.HUNTING then
		self.beamCharged = false
		self.sprite:idle()
	end
	if self.beam == nil and self.beamTarget ~= -1 then
		local Ballistica = J.Ballistica
		self.beam = Class.make(Ballistica, self.pos, self.beamTarget, Ballistica.STOP_SOLID)
		self.sprite:turnTo(self.pos, self.beamTarget)
	end
	if self.beamCooldown > 0 then
		self.beamCooldown -= 1
	end
	return Mob.act(self)
end

function Eye:doAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	self.beam = Class.make(Ballistica, self.pos, self.beamTarget, Ballistica.STOP_SOLID)
	if
		self.beamCooldown > 0
		or (not self.beamCharged and not self.beam:subPath(1, self.beam.dist):contains(enemy.pos))
	then
		return Mob.doAttack(self, enemy)
	elseif not self.beamCharged then
		self.sprite:charge(enemy.pos)
		self:spend(f32(self:attackDelay() * 2))
		self.beamCharged = true
		return true
	else
		self:spend(self:attackDelay())

		local heroFOV = J.Dungeon.level.heroFOV
		if heroFOV[self.pos] or heroFOV[self.beam.collisionPos] then
			self.sprite:zap(self.beam.collisionPos)
			return false
		else
			self.sprite:idle()
			self:deathGaze()
			return true
		end
	end
end

function Eye:damage(dmg: number, src: any)
	if self.beamCharged then
		dmg = Jm.idiv(dmg, 4)
	end
	Mob.damage(self, dmg, src)
end

function Eye:die(cause: any)
	self.flying = false
	Mob.die(self, cause)
end

function Eye:deathGaze()
	if not self.beamCharged or self.beamCooldown > 0 or self.beam == nil then
		return
	end
	local Dungeon, Actor, Random = J.Dungeon, J.Actor, J.Random

	self.beamCharged = false
	self.beamCooldown = Random.IntRange(4, 6)

	local terrainAffected = false

	J.Invisibility.dispel(self)
	for _, pos in self.beam:subPath(1, self.beam.dist) do
		if Dungeon.level.flamable[pos] then
			Dungeon.level:destroy(pos)
			J.GameScene.updateMap(pos)
			terrainAffected = true
		end

		local ch = Actor.findChar(pos)
		if ch == nil then
			continue
		end

		if J.Char.hit(self, ch, true) then
			local dmg = Random.NormalIntRange(30, 50)
			dmg = Jm.round(f32(dmg * J.AscensionChallenge.statModifier(self)))

			ch:damage(dmg, Class.make(DeathGaze))

			if Dungeon.level.heroFOV[pos] then
				ch.sprite:flash()
				J.CellEmitter.center(pos):burst(J.PurpleParticle.BURST, Random.IntRange(1, 2))
			end

			if not ch:isAlive() and ch == Dungeon.hero then
				J.Badges.validateDeathFromEnemyMagic()
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(self, "deathgaze_kill"))
			end
		else
			ch.sprite:showStatus(J.CharSprite.NEUTRAL, ch:defenseVerb())
		end
	end

	if terrainAffected then
		Dungeon.observe()
	end

	self.beam = nil
	self.beamTarget = -1
end

--generates an average of 1 dew, 0.25 seeds, and 0.25 stones
function Eye:createLoot(): any
	local Dungeon, Random, Generator = J.Dungeon, J.Random, J.Generator
	local Dewdrop = J.Dewdrop
	local loot
	local r = Random.Int(4)
	if r == 2 then
		loot = Generator.randomUsingDefaults(Generator.Category.SEED)
	elseif r == 3 then
		loot = Generator.randomUsingDefaults(Generator.Category.STONE)
	else
		loot = Class.make(Dewdrop)
		local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
		local ofs
		repeat
			ofs = NEIGHBOURS8[Random.Int(8)]
		until not (Dungeon.level.solid[self.pos + ofs] and not Dungeon.level.passable[self.pos + ofs])
		if Dungeon.level.heaps:get(self.pos + ofs) == nil then
			Dungeon.level:drop(Class.make(Dewdrop), self.pos + ofs).sprite:drop(self.pos)
		else
			Dungeon.level:drop(Class.make(Dewdrop), self.pos + ofs).sprite:drop(self.pos + ofs)
		end
	end
	return loot
end

local BEAM_TARGET = "beamTarget"
local BEAM_COOLDOWN = "beamCooldown"
local BEAM_CHARGED = "beamCharged"

function Eye:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(BEAM_TARGET, self.beamTarget)
	bundle:put(BEAM_COOLDOWN, self.beamCooldown)
	bundle:put(BEAM_CHARGED, self.beamCharged)
end

function Eye:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	if bundle:contains(BEAM_TARGET) then
		self.beamTarget = bundle:getInt(BEAM_TARGET)
	end
	self.beamCooldown = bundle:getInt(BEAM_COOLDOWN)
	self.beamCharged = bundle:getBoolean(BEAM_CHARGED)
end

-- ---------- Eye.Hunting (private inner, a Mob.Hunting) ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	--even if enemy isn't seen, attack them if the beam is charged
	if mob.beamCharged and mob.enemy ~= nil and mob:canAttack(mob.enemy) then
		mob.enemySeen = enemyInFOV
		return mob:doAttack(mob.enemy)
	end
	return Mob.Hunting.act(self, enemyInFOV, justAlerted)
end

return Eye
