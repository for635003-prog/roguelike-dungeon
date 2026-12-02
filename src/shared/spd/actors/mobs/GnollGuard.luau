-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/GnollGuard.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Its inner Wandering is `GnollGuard.Wandering`, holding its mob as `mob`
-- (Mob.luau's header). Checked against the compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local GnollGuard = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollGuard", Mob)

local Wandering =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.GnollGuard$Wandering", Mob.Wandering))
GnollGuard.Wandering = Wandering

function GnollGuard:init()
	Mob.init(self)
	self.spriteClass = J.GnollGuardSprite

	self.HT = 35
	self.HP = self.HT
	self._defenseSkill = 15

	self.EXP = 7
	self.maxLvl = -2

	self.loot = J.Spear
	self._lootChance = f32(0.1)

	self.WANDERING = Class.make(Wandering, self)

	self.sapperID = -1
end

function GnollGuard:linkSapper(sapper: any)
	self.sapperID = sapper:id()
	if Class.isA(self.sprite, J.GnollGuardSprite) then
		self.sprite:setupArmor()
	end
end

function GnollGuard:hasSapper(): boolean
	local Actor = J.Actor
	return self.sapperID ~= -1
		and Class.isA(Actor.findById(self.sapperID), J.GnollSapper)
		and Actor.findById(self.sapperID):isAlive()
end

function GnollGuard:loseSapper()
	if self.sapperID ~= -1 then
		self.sapperID = -1
		if Class.isA(self.sprite, J.GnollGuardSprite) then
			self.sprite:loseArmor()
		end
	end
end

function GnollGuard:damage(dmg: number, src: any)
	if self:hasSapper() then
		dmg = Jm.idiv(dmg, 4)
	end
	Mob.damage(self, dmg, src)
end

function GnollGuard:incomingDOT(): number
	if not self.needsIncomingDOTUpdate then
		return self.cachedIncomingDOT
	else
		local DOT = Mob.incomingDOT(self)
		if self:hasSapper() then
			DOT = Jm.idiv(DOT, 4)
		end
		self.cachedIncomingDOT = DOT
		return self.cachedIncomingDOT
	end
end

function GnollGuard:damageRoll(): number
	local Random = J.Random
	if self.enemy ~= nil and not J.Dungeon.level:adjacent(self.pos, self.enemy.pos) then
		return Random.NormalIntRange(16, 22)
	else
		return Random.NormalIntRange(6, 12)
	end
end

function GnollGuard:attackProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	local dmg = Mob.attackProc(self, enemy, damage)
	if enemy == Dungeon.hero and not Dungeon.level:adjacent(self.pos, enemy.pos) and dmg > 12 then
		J.GLog.n(J.Messages.get(self, "spear_warn"))
	end
	return dmg
end

function GnollGuard:attackSkill(_target: any): number
	return 20
end

function GnollGuard:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 6)
end

function GnollGuard:canAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	--cannot 'curve' spear hits like the hero, requires fairly open space to hit at a distance
	return J.Dungeon.level:distance(enemy.pos, self.pos) <= 2
		and Class.make(Ballistica, self.pos, enemy.pos, Ballistica.PROJECTILE).collisionPos == enemy.pos
		and Class.make(Ballistica, enemy.pos, self.pos, Ballistica.PROJECTILE).collisionPos == self.pos
end

function GnollGuard:description(): string
	if self:hasSapper() then
		return Mob.description(self) .. "\n\n" .. J.Messages.get(self, "desc_armor")
	else
		return Mob.description(self)
	end
end

local SAPPER_ID = "sapper_id"

function GnollGuard:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(SAPPER_ID, self.sapperID)
end

function GnollGuard:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.sapperID = bundle:getInt(SAPPER_ID)
end

-- ---------- GnollGuard.Wandering (public inner, a Mob.Wandering) ----------

function Wandering:randomDestination(): number
	local mob = self.mob
	if mob:hasSapper() then
		return J.Actor.findById(mob.sapperID).pos
	else
		return Mob.Wandering.randomDestination(self)
	end
end

return GnollGuard
