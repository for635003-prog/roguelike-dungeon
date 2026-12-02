-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/FungalSentry.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its private inner Waiting is `FungalSentry.Waiting`, holding its mob as `mob`
-- (Mob.luau's header). Checked against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local FungalSentry = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalSentry", Mob)

local Waiting =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.FungalSentry$Waiting", Mob.Wandering))
FungalSentry.Waiting = Waiting

function FungalSentry:init()
	Mob.init(self)
	self.spriteClass = J.FungalSentrySprite

	self.HT = 200
	self.HP = self.HT
	self._defenseSkill = 12

	self.EXP = 10
	self.maxLvl = -2

	self.WANDERING = Class.make(Waiting, self)
	self.state = self.WANDERING

	self._properties:add(J.Char.Property.IMMOVABLE)
	self._properties:add(J.Char.Property.MINIBOSS)

	self.immunities:add(J.ToxicGas)
	self.immunities:add(J.Poison)
end

function FungalSentry:reset(): boolean
	return true
end

function FungalSentry:spawningWeight(): number
	return 0
end

function FungalSentry:getCloser(_target: number): boolean
	return false
end

function FungalSentry:getFurther(_target: number): boolean
	return false
end

function FungalSentry:damageRoll(): number
	return J.Random.NormalIntRange(5, 10)
end

--TODO attack is a little permissive atm?
function FungalSentry:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	return Mob.canAttack(self, enemy)
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
end

--TODO if we want to allow them to be literally killed, probably should give them a heal if hero is out of FOV, or similar
function FungalSentry:attackProc(enemy: any, damage: number): number
	J.Buff.affect(enemy, J.Poison):extend(6)
	return Mob.attackProc(self, enemy, damage)
end

function FungalSentry:attackSkill(_target: any): number
	return 50
end

-- ---------- FungalSentry.Waiting (private inner, a Mob.Wandering) ----------

function Waiting:act(enemyInFOV: boolean, _justAlerted: boolean): boolean
	--always notices the hero
	if enemyInFOV then
		return self:noticeEnemy()
	else
		return self:continueWandering()
	end
end

function Waiting:noticeEnemy(): boolean
	self.mob:spend(J.Actor.TICK)
	return Mob.Wandering.noticeEnemy(self)
end

return FungalSentry
