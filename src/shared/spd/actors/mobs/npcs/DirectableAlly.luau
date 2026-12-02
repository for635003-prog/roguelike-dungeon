-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/npcs/DirectableAlly.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its private Wandering and Hunting states are `DirectableAlly.Wandering` and
-- `DirectableAlly.Hunting`, extending Mob's, made in init as Piranha's are (docs/PORTING.md
-- section 9).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local NPC = J.NPC
local Mob = J.Mob
local DirectableAlly = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.DirectableAlly", NPC)

local function state(name: string, super: any): any
	return Class.inner(
		Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.npcs.DirectableAlly$" .. name, super)
	)
end

local Wandering = state("Wandering", Mob.Wandering)
local Hunting = state("Hunting", Mob.Hunting)
DirectableAlly.Wandering = Wandering
DirectableAlly.Hunting = Hunting

function DirectableAlly:init()
	NPC.init(self)
	self.alignment = J.Char.Alignment.ALLY
	self.intelligentAlly = true
	self.WANDERING = Class.make(Wandering, self)
	self.HUNTING = Class.make(Hunting, self)
	self.state = self.WANDERING

	--before other mobs
	self._actPriority = J.Actor.MOB_PRIO + 1

	self.attacksAutomatically = true

	self.defendingPos = -1
	self.movingToDefendPos = false
end

function DirectableAlly:defendPos(cell: number)
	self.defendingPos = cell
	self.movingToDefendPos = true
	self:aggro(nil)
	self.state = self.WANDERING
end

function DirectableAlly:clearDefensingPos()
	self.defendingPos = -1
	self.movingToDefendPos = false
end

function DirectableAlly:followHero()
	self.defendingPos = -1
	self.movingToDefendPos = false
	self:aggro(nil)
	self.state = self.WANDERING
end

function DirectableAlly:targetChar(ch: any)
	self.defendingPos = -1
	self.movingToDefendPos = false
	self:aggro(ch)
	self.target = ch.pos
end

function DirectableAlly:aggro(ch: any)
	self.enemy = ch
	if not self.movingToDefendPos and self.state ~= self.PASSIVE then
		self.state = self.HUNTING
	end
end

function DirectableAlly:directTocell(cell: number)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local ENEMY = J.Char.Alignment.ENEMY
	if
		not Dungeon.level.heroFOV[cell]
		or Actor.findChar(cell) == nil
		or (Actor.findChar(cell) ~= Dungeon.hero and Actor.findChar(cell).alignment ~= ENEMY)
	then
		self:defendPos(cell)
		return
	end

	if Actor.findChar(cell) == Dungeon.hero then
		self:followHero()
	elseif Actor.findChar(cell).alignment == ENEMY then
		self:targetChar(Actor.findChar(cell))
	end
end

local DEFEND_POS = "defend_pos"
local MOVING_TO_DEFEND = "moving_to_defend"

function DirectableAlly:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(DEFEND_POS, self.defendingPos)
	bundle:put(MOVING_TO_DEFEND, self.movingToDefendPos)
end

function DirectableAlly:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	if bundle:contains(DEFEND_POS) then
		self.defendingPos = bundle:getInt(DEFEND_POS)
	end
	self.movingToDefendPos = bundle:getBoolean(MOVING_TO_DEFEND)
end

-- ---------- Wandering ----------

function Wandering:act(enemyInFOV: boolean, _justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon = J.Dungeon
	if
		enemyInFOV
		and mob.attacksAutomatically
		and not mob.movingToDefendPos
		and (mob.defendingPos == -1 or not Dungeon.level.heroFOV[mob.defendingPos] or mob:canAttack(mob.enemy))
	then
		mob.enemySeen = true

		mob:notice()
		mob.alerted = true
		mob.state = mob.HUNTING
		mob.target = mob.enemy.pos
	else
		mob.enemySeen = false

		local oldPos = mob.pos
		mob.target = if mob.defendingPos ~= -1 then mob.defendingPos else Dungeon.hero.pos
		--always move towards the hero when wandering
		if mob:getCloser(mob.target) then
			mob:spend(f32(1 / mob:speed()))
			if mob.pos == mob.defendingPos then
				mob.movingToDefendPos = false
			end
			return mob:moveSprite(oldPos, mob.pos)
		else
			--if it can't move closer to defending pos, then give up and defend current position
			if mob.movingToDefendPos then
				mob.defendingPos = mob.pos
				mob.movingToDefendPos = false
			end
			mob:spend(J.Actor.TICK)
		end
	end
	return true
end

-- ---------- Hunting ----------

function Hunting:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local Dungeon = J.Dungeon
	if
		enemyInFOV
		and mob.defendingPos ~= -1
		and Dungeon.level.heroFOV[mob.defendingPos]
		and not mob:canAttack(mob.enemy)
	then
		mob.target = mob.defendingPos
		mob.state = mob.WANDERING
		return true
	end
	return Mob.Hunting.act(self, enemyInFOV, justAlerted)
end

return DirectableAlly
