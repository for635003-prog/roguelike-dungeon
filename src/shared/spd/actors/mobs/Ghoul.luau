-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Ghoul.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested GhoulLifeLink (Ghoul.GhoulLifeLink, a Buff). Its private
-- Sleeping and Wandering are `Ghoul.Sleeping` and `Ghoul.Wandering`, holding their mob as `mob`
-- (Mob.luau's header). The casts `(GhoulSprite) sprite` are the sprite as it is. Checked against
-- the compiled original by tests/spec/city_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Buff = J.Buff
local Ghoul = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul", Mob)

local function state(name: string, super: any): any
	return Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul$" .. name, super))
end

local Sleeping = state("Sleeping", Mob.Sleeping)
local Wandering = state("Wandering", Mob.Wandering)
Ghoul.Sleeping = Sleeping
Ghoul.Wandering = Wandering

function Ghoul:init()
	Mob.init(self)
	self.spriteClass = J.GhoulSprite

	self.HT = 45
	self.HP = self.HT
	self._defenseSkill = 20

	self.EXP = 5
	self.maxLvl = 20

	self.SLEEPING = Class.make(Sleeping, self)
	self.WANDERING = Class.make(Wandering, self)
	self.state = self.SLEEPING

	self.loot = J.Gold
	self._lootChance = f32(0.2)

	self._properties:add(J.Char.Property.UNDEAD)

	self.timesDowned = 0
	self.partnerID = -1

	self.beingLifeLinked = false
end

function Ghoul:damageRoll(): number
	return J.Random.NormalIntRange(16, 22)
end

function Ghoul:attackSkill(_target: any): number
	return 24
end

function Ghoul:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 4)
end

function Ghoul:spawningWeight(): number
	return f32(0.5)
end

local PARTNER_ID = "partner_id"
local TIMES_DOWNED = "times_downed"

function Ghoul:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(PARTNER_ID, self.partnerID)
	bundle:put(TIMES_DOWNED, self.timesDowned)
end

function Ghoul:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.partnerID = bundle:getInt(PARTNER_ID)
	self.timesDowned = bundle:getInt(TIMES_DOWNED)
end

function Ghoul:act(): boolean
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	--create a child
	if self.partnerID == -1 then
		local candidates = Class.make(J.ArrayList)

		local level = Dungeon.level
		local pos = self.pos
		local neighbours = JArray.of(pos + 1, pos - 1, pos + level:width(), pos - level:width())
		for _, n in neighbours do
			if
				level.passable[n]
				and Actor.findChar(n) == nil
				and (not Char.hasProp(self, Char.Property.LARGE) or level.openSpace[n])
			then
				candidates:add(n)
			end
		end

		if not candidates:isEmpty() then
			local child = Class.make(Ghoul)
			child.partnerID = self:id()
			self.partnerID = child:id()
			if self.state ~= self.SLEEPING then
				child.state = child.WANDERING
			end

			child.pos = J.Random.element(candidates)

			J.GameScene.add(child)
			Dungeon.level:occupyCell(child)

			if self.sprite.visible then
				Actor.add(Class.make(J.Pushing, child, self.pos, child.pos))
			end

			--champion buff, mainly
			for _, b in self:buffs() do
				if b.revivePersists then
					Buff.affect(child, Class.of(b))
				end
			end
		end
	end
	return Mob.act(self)
end

function Ghoul:die(cause: any)
	local Dungeon = J.Dungeon
	if cause ~= J.Chasm and cause ~= Ghoul.GhoulLifeLink and not Dungeon.level.pit[self.pos] then
		local nearby = Ghoul.GhoulLifeLink.searchForHost(self)
		if nearby ~= nil then
			self.beingLifeLinked = true
			self.timesDowned += 1
			J.Actor.remove(self)
			Dungeon.level.mobs:remove(self)
			Buff.append(nearby, Ghoul.GhoulLifeLink):set(self.timesDowned * 5, self)
			self.sprite:crumple()
			return
		end
	end

	Mob.die(self, cause)
end

function Ghoul:isAlive(): boolean
	return Mob.isAlive(self) or self.beingLifeLinked
end

function Ghoul:isActive(): boolean
	return not self.beingLifeLinked and self:isAlive()
end

function Ghoul:onRemove()
	if self.beingLifeLinked then
		local Marked = J.SacrificialFire.Marked
		for _, buff in self:buffs() do
			-- selene: allow(empty_if)
			if Class.isA(buff, Marked) then
				--don't remove and postpone so marked stays on
				Buff.prolong(self, Marked, self.timesDowned * 5)
			elseif buff.revivePersists then
				--don't remove
			else
				buff:detach()
			end
		end
	else
		Mob.onRemove(self)
	end
end

-- ---------- Ghoul.Sleeping (private inner, a Mob.Sleeping) ----------

function Sleeping:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	local partner = J.Actor.findById(mob.partnerID)
	if partner ~= nil and partner.state ~= partner.SLEEPING then
		mob.state = mob.WANDERING
		mob.target = partner.pos
		return true
	else
		return Mob.Sleeping.act(self, enemyInFOV, justAlerted)
	end
end

-- ---------- Ghoul.Wandering (private inner, a Mob.Wandering) ----------

function Wandering:continueWandering(): boolean
	local mob = self.mob
	mob.enemySeen = false

	local partner = J.Actor.findById(mob.partnerID)
	if
		partner ~= nil
		and (partner.state ~= partner.WANDERING or J.Dungeon.level:distance(mob.pos, partner.target) > 1)
	then
		mob.target = partner.pos
		local oldPos = mob.pos
		if mob:getCloser(mob.target) then
			mob:spend(f32(1 / mob:speed()))
			return mob:moveSprite(oldPos, mob.pos)
		else
			mob:spend(J.Actor.TICK)
			return true
		end
	else
		return Mob.Wandering.continueWandering(self)
	end
end

-- ---------- Ghoul.GhoulLifeLink (public static, a Buff) ----------

local GhoulLifeLink = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Ghoul$GhoulLifeLink", Buff)
Ghoul.GhoulLifeLink = GhoulLifeLink

function GhoulLifeLink:init()
	Buff.init(self)
	self.ghoul = nil
	self.turnsToRevive = 0
end

function GhoulLifeLink:act(): boolean
	local Dungeon, Actor, Char = J.Dungeon, J.Actor, J.Char
	local target, ghoul = self.target, self.ghoul
	if target.alignment ~= ghoul.alignment then
		self:detach()
		return true
	end

	local level = Dungeon.level
	if target.fieldOfView == nil then
		target.fieldOfView = JArray.new(level:length(), false)
		level:updateFieldOfView(target, target.fieldOfView)
	end

	if not target.fieldOfView[ghoul.pos] and level:distance(ghoul.pos, target.pos) >= 4 then
		self:detach()
		return true
	end

	if level.pit[ghoul.pos] then
		Buff.detach(self)
		ghoul.beingLifeLinked = false
		ghoul:die(self)
		return true
	end

	--have to delay this manually here are a downed ghouls can't be directly frozen otherwise
	if target:buff(J.Challenge.DuelParticipant) == nil then
		self.turnsToRevive -= 1
	end
	if self.turnsToRevive <= 0 then
		if Actor.findChar(ghoul.pos) ~= nil then
			local candidates = Class.make(J.ArrayList)
			for _, n in J.PathFinder.NEIGHBOURS8 do
				local cell = ghoul.pos + n
				if
					level.passable[cell]
					and Actor.findChar(cell) == nil
					and (not Char.hasProp(ghoul, Char.Property.LARGE) or level.openSpace[cell])
				then
					candidates:add(cell)
				end
			end
			if candidates:size() > 0 then
				local newPos = J.Random.element(candidates)
				Actor.add(Class.make(J.Pushing, ghoul, ghoul.pos, newPos))
				ghoul.pos = newPos
			else
				self:spend(Actor.TICK)
				return true
			end
		end
		ghoul.HP = Jm.round(f32(ghoul.HT / 10))
		ghoul.beingLifeLinked = false
		Actor.add(ghoul)
		ghoul:timeToNow()
		level.mobs:add(ghoul)
		level:occupyCell(ghoul)
		ghoul.sprite:idle()
		ghoul.sprite:showStatusWithIcon(
			J.CharSprite.POSITIVE,
			tostring(Jm.round(f32(ghoul.HT / 10))),
			J.FloatingText.HEALING
		)
		if ghoul.enemy ~= nil and ghoul.enemy.alignment == ghoul.alignment then
			ghoul.enemy = nil --reset enemy
		end
		Buff.detach(self)
		return true
	end

	self:spend(Actor.TICK)
	return true
end

function GhoulLifeLink:updateVisibility()
	local ghoul = self.ghoul
	if ghoul ~= nil and ghoul.sprite ~= nil then
		ghoul.sprite.visible = J.Dungeon.level.heroFOV[ghoul.pos]
	end
end

function GhoulLifeLink:set(turns: number, ghoul: any)
	self.ghoul = ghoul
	self.turnsToRevive = turns
end

function GhoulLifeLink:fx(on: boolean)
	local ghoul = self.ghoul
	if on and ghoul ~= nil and ghoul.sprite == nil then
		J.GameScene.addSprite(ghoul)
		ghoul.sprite:crumple()
	end
end

function GhoulLifeLink:detach()
	Buff.detach(self)
	local newHost = GhoulLifeLink.searchForHost(self.ghoul)
	if newHost ~= nil then
		self:attachTo(newHost)
		self:timeToNow()
	else
		self.ghoul.beingLifeLinked = false
		self.ghoul:die(self)
	end
end

local GHOUL = "ghoul"
local LEFT = "left"

function GhoulLifeLink:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(GHOUL, self.ghoul)
	bundle:put(LEFT, self.turnsToRevive)
end

function GhoulLifeLink:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.ghoul = bundle:get(GHOUL)
	self.ghoul.beingLifeLinked = true
	self.turnsToRevive = bundle:getInt(LEFT)
end

function GhoulLifeLink.searchForHost(dieing: any): any
	local Dungeon = J.Dungeon
	local SpectatorFreeze = J.Challenge.SpectatorFreeze
	for _, ch in J.Actor.chars() do
		--don't count hero ally ghouls or duel frozen ghouls
		if
			ch ~= dieing
			and Class.isA(ch, Ghoul)
			and ch.alignment == dieing.alignment
			and ch:buff(SpectatorFreeze) == nil
		then
			if ch.fieldOfView == nil then
				ch.fieldOfView = JArray.new(Dungeon.level:length(), false)
				Dungeon.level:updateFieldOfView(ch, ch.fieldOfView)
			end
			if ch.fieldOfView[dieing.pos] or Dungeon.level:distance(ch.pos, dieing.pos) < 4 then
				return ch
			end
		end
	end
	return nil
end

return Ghoul
