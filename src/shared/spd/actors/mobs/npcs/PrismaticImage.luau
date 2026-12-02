-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/PrismaticImage.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The method `sprite()` is Mob's `sprite_()` (docs/PORTING.md section 9). Its private Wandering is
-- `PrismaticImage.Wandering`, extending Mob's, made in init as Ghost's is.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local NPC = J.NPC
local PrismaticImage = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.PrismaticImage", NPC)

local Wandering = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.PrismaticImage$Wandering", J.Mob.Wandering)
)
PrismaticImage.Wandering = Wandering

function PrismaticImage:init()
	NPC.init(self)
	self.spriteClass = J.PrismaticSprite

	self.HT = 10
	self.HP = self.HT
	self._defenseSkill = 1

	self.alignment = J.Char.Alignment.ALLY
	self.intelligentAlly = true
	self.state = self.HUNTING

	self.WANDERING = Class.make(Wandering, self)

	--before other mobs
	self._actPriority = J.Actor.MOB_PRIO + 1

	self.hero = nil :: any
	self.heroID = 0
	self.armTier = 0

	self.deathTimer = -1

	self.immunities:add(J.ToxicGas)
	self.immunities:add(J.CorrosiveGas)
	self.immunities:add(J.Burning)
	self.immunities:add(J.AllyBuff)
end

function PrismaticImage:act(): boolean
	if not self:isAlive() then
		self.deathTimer -= 1

		if self.deathTimer > 0 then
			self.sprite:alpha(f32((self.deathTimer + 3) / 8))
			self:spend(J.Actor.TICK)
		else
			self:destroy()
			self.sprite:die()
		end
		return true
	end

	if self.deathTimer ~= -1 then
		if self.paralysed == 0 then
			self.sprite:remove(J.CharSprite.State.PARALYSED)
		end
		self.deathTimer = -1
		self.sprite:resetColor()
	end

	if self.hero == nil then
		self.hero = J.Actor.findById(self.heroID)
		if self.hero == nil then
			self:destroy()
			self.sprite:die()
			return true
		end
	end

	if self.hero:tier() ~= self.armTier then
		self.armTier = self.hero:tier()
		self.sprite:updateArmor(self.armTier)
	end

	return NPC.act(self)
end

function PrismaticImage:die(cause: any)
	if self.deathTimer == -1 then
		if cause == J.Chasm then
			NPC.die(self, cause)
		else
			self.deathTimer = 5
			self.sprite:add(J.CharSprite.State.PARALYSED)
		end
	end
end

function PrismaticImage:isActive(): boolean
	return self:isAlive() or self.deathTimer > 0
end

local HEROID = "hero_id"
local TIMER = "timer"

function PrismaticImage:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(HEROID, self.heroID)
	bundle:put(TIMER, self.deathTimer)
end

function PrismaticImage:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self.heroID = bundle:getInt(HEROID)
	self.deathTimer = bundle:getInt(TIMER)
end

function PrismaticImage:duplicate(hero: any, HP: number)
	self.hero = hero
	self.heroID = self.hero:id()
	self.HP = HP
	self.HT = J.PrismaticGuard.maxHP(hero)
end

function PrismaticImage:damageRoll(): number
	local hero = self.hero
	if hero ~= nil then
		return J.Random.NormalIntRange(2 + hero.lvl // 4, 4 + hero.lvl // 2)
	else
		return J.Random.NormalIntRange(2, 4)
	end
end

function PrismaticImage:attackSkill(_target: any): number
	local hero = self.hero
	if hero ~= nil then
		--same base attack skill as hero, benefits from accuracy ring
		return Jm.toInt(f32((9 + hero.lvl) * J.RingOfAccuracy.accuracyMultiplier(hero)))
	else
		return 0
	end
end

function PrismaticImage:defenseSkill(enemy: any): number
	local hero = self.hero
	if hero ~= nil then
		local baseEvasion = 4 + hero.lvl
		local heroEvasion = Jm.toInt(f32((4 + hero.lvl) * J.RingOfEvasion.evasionMultiplier(hero)))
		if hero.belongings:armor() ~= nil then
			heroEvasion = Jm.toInt(hero.belongings:armor():evasionFactor(self, heroEvasion))
		end

		--if the hero has more/less evasion, 50% of it is applied
		--includes ring of evasion and armor boosts
		return Jm.idiv(NPC.defenseSkill(self, enemy) * (baseEvasion + heroEvasion), 2)
	else
		return 0
	end
end

function PrismaticImage:drRoll(): number
	local dr = NPC.drRoll(self)
	if self.hero ~= nil then
		return dr + self.hero:drRoll()
	else
		return dr
	end
end

function PrismaticImage:defenseProc(enemy: any, damage: number): number
	local hero = self.hero
	if hero ~= nil and hero.belongings:armor() ~= nil then
		damage = hero.belongings:armor():proc(enemy, self, damage)
	end
	return NPC.defenseProc(self, enemy, damage)
end

function PrismaticImage:glyphLevel(cls: any): number
	if self.hero ~= nil then
		return math.max(NPC.glyphLevel(self, cls), self.hero:glyphLevel(cls))
	else
		return NPC.glyphLevel(self, cls)
	end
end

function PrismaticImage:attackProc(enemy: any, damage: number): number
	if Class.isA(enemy, J.Mob) then
		enemy:aggro(self)
	end

	return NPC.attackProc(self, enemy, damage)
end

function PrismaticImage:sprite_(): any
	local s = NPC.sprite_(self)

	self.hero = J.Actor.findById(self.heroID)
	if self.hero ~= nil then
		self.armTier = self.hero:tier()
	else
		self.armTier = 1
	end
	s:updateArmor(self.armTier)
	return s
end

-- ---------------- Wandering ----------------

function Wandering:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if not enemyInFOV then
		J.Buff.affect(mob.hero, J.PrismaticGuard):set(mob)
		mob:destroy()
		J.CellEmitter.get(mob.pos):start(J.Speck.factory(J.Speck.LIGHT), f32(0.2), 3)
		mob.sprite:die()
		J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
		return true
	else
		return J.Mob.Wandering.act(self, enemyInFOV, justAlerted)
	end
end

return PrismaticImage
