-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Bee.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The field `potPos` shares its name with the method, so it is `_potPos` (docs/PORTING.md
-- section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Mob = J.Mob
local Bee = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Bee", Mob)

local LEVEL = "level"
local POTPOS = "potpos"
local POTHOLDER = "potholder"
local ALIGMNENT = "alignment"

function Bee:init()
	Mob.init(self)
	self.spriteClass = J.BeeSprite

	self.viewDistance = 4

	self.EXP = 0

	self.flying = true
	self.state = self.WANDERING

	--only applicable when the bee is charmed with elixir of honeyed healing
	self.intelligentAlly = true

	self.level = 0

	---1 refers to a pot that has gone missing.
	self._potPos = 0
	---1 for no owner
	self.potHolder = 0
end

function Bee:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(LEVEL, self.level)
	bundle:put(POTPOS, self._potPos)
	bundle:put(POTHOLDER, self.potHolder)
	bundle:put(ALIGMNENT, self.alignment)
end

function Bee:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self:spawn(bundle:getInt(LEVEL))
	self._potPos = bundle:getInt(POTPOS)
	self.potHolder = bundle:getInt(POTHOLDER)
	if bundle:contains(ALIGMNENT) then
		self.alignment = bundle:getEnum(ALIGMNENT, J.Char.Alignment)
	end
end

function Bee:die(cause: any)
	self.flying = false
	Mob.die(self, cause)
end

function Bee:spawn(level: number)
	self.level = level

	self.HT = (2 + level) * 4
	self._defenseSkill = 9 + level
end

function Bee:setPotInfo(potPos: number, potHolder: any)
	self._potPos = potPos
	if potHolder == nil then
		self.potHolder = -1
	else
		self.potHolder = potHolder:id()
	end
end

function Bee:potPos(): number
	return self._potPos
end

function Bee:potHolderID(): number
	return self.potHolder
end

function Bee:attackSkill(_target: any): number
	return self._defenseSkill
end

function Bee:damageRoll(): number
	return J.Random.NormalIntRange(self.HT // 10, self.HT // 4)
end

function Bee:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)
	if Class.isA(enemy, Mob) then
		enemy:aggro(self)
	end
	return damage
end

function Bee:add(buff: any): boolean
	if Mob.add(self, buff) then
		--TODO maybe handle honeyed bees with their own ally buff?
		if Class.isA(buff, J.AllyBuff) then
			self.intelligentAlly = false
			self:setPotInfo(-1, nil)
		end
		return true
	end
	return false
end

function Bee:chooseEnemy(): any
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Alignment = J.Char.Alignment
	local level = Dungeon.level
	local potPos = self._potPos
	--if the pot is no longer present, default to regular AI behaviour
	if self.alignment == Alignment.ALLY or (self.potHolder == -1 and potPos == -1) then
		return Mob.chooseEnemy(self)

	--if something is holding the pot, target that
	elseif Actor.findById(self.potHolder) ~= nil then
		return Actor.findById(self.potHolder)

	--if the pot is on the ground
	else
		local Amok = J.Amok
		local Aggression = J.StoneOfAggression.Aggression
		--copypasta from regular mob logic for aggression with added limit for pot distance
		if
			(self.alignment == Alignment.ENEMY or self:buff(Amok) ~= nil)
			and self.state ~= self.PASSIVE
			and self.state ~= self.SLEEPING
		then
			local enemy = self.enemy
			if enemy ~= nil and enemy:buff(Aggression) ~= nil and level:distance(enemy.pos, potPos) <= 3 then
				self.state = self.HUNTING
				return enemy
			end
			for _, ch in Actor.chars() do
				if
					ch ~= self
					and self.fieldOfView[ch.pos]
					and level:distance(ch.pos, potPos) <= 3
					and ch:buff(Aggression) ~= nil
				then
					self.state = self.HUNTING
					return ch
				end
			end
		end

		local enemy = self.enemy
		--try to find a new enemy in these circumstances
		if
			enemy == nil
			or not enemy:isAlive()
			or not Actor.chars():contains(enemy)
			or self.state == self.WANDERING
			or level:distance(enemy.pos, potPos) > 3
			or (self.alignment == Alignment.ALLY and enemy.alignment == Alignment.ALLY)
			or (self:buff(Amok) == nil and enemy:isInvulnerable(Class.of(self)))
		then
			--target closest potential enemy near the pot
			local closest = nil
			for _, mob in level.mobs do
				if
					not (mob == self)
					and level:distance(mob.pos, potPos) <= 3
					and mob.alignment ~= Alignment.NEUTRAL
					and not mob:isInvulnerable(Class.of(self))
					and not (self.alignment == Alignment.ALLY and mob.alignment == Alignment.ALLY)
				then
					if closest == nil or level:distance(closest.pos, self.pos) > level:distance(mob.pos, self.pos) then
						closest = mob
					end
				end
			end

			if closest ~= nil then
				return closest
			else
				if self.alignment ~= Alignment.ALLY and level:distance(Dungeon.hero.pos, potPos) <= 3 then
					return Dungeon.hero
				else
					return nil
				end
			end
		else
			return enemy
		end
	end
end

function Bee:getCloser(target: number): boolean
	local Dungeon = J.Dungeon
	local AllyBuff = J.AllyBuff
	if self.alignment == J.Char.Alignment.ALLY and self.enemy == nil and self:buffs(AllyBuff):isEmpty() then
		target = Dungeon.hero.pos
	elseif self.enemy ~= nil and J.Actor.findById(self.potHolder) == self.enemy then
		target = self.enemy.pos
	elseif
		self._potPos ~= -1 and (self.state == self.WANDERING or Dungeon.level:distance(target, self._potPos) > 3)
	then
		if not Dungeon.level:insideMap(self._potPos) then
			self._potPos = -1
		else
			target = self._potPos
			self.target = target
		end
	end
	return Mob.getCloser(self, target)
end

function Bee:description(): string
	if self.alignment == J.Char.Alignment.ALLY and self:buffs(J.AllyBuff):isEmpty() then
		return J.Messages.get(self, "desc_honey")
	else
		return Mob.description(self)
	end
end

return Bee
