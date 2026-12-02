-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/CrystalGuardian.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The field `recovering` shares its name with the method recovering(), so it is
-- `_recovering` (docs/PORTING.md section 3). Its protected inner Sleeping is
-- `CrystalGuardian.Sleeping`, holding its mob as `mob` (Mob.luau's header). Checked against the
-- compiled original by tests/spec/mining_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local CrystalGuardian = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalGuardian", Mob)

local Sleeping = Class.inner(
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.CrystalGuardian$Sleeping", Mob.Sleeping)
)
CrystalGuardian.Sleeping = Sleeping

function CrystalGuardian:init()
	Mob.init(self)
	self.spriteClass = J.CrystalGuardianSprite

	self.HT = 100
	self.HP = self.HT
	self._defenseSkill = 14

	self.EXP = 10
	self.maxLvl = -2

	self.SLEEPING = Class.make(Sleeping, self)
	self.state = self.SLEEPING

	self._properties:add(J.Char.Property.INORGANIC)
	self._properties:add(J.Char.Property.MINIBOSS)

	self._recovering = false

	-- the constructor's body
	local CrystalGuardianSprite = J.CrystalGuardianSprite
	local r = J.Random.Int(3)
	if r == 1 then
		self.spriteClass = CrystalGuardianSprite.Green
	elseif r == 2 then
		self.spriteClass = CrystalGuardianSprite.Red
	else
		self.spriteClass = CrystalGuardianSprite.Blue
	end
end

function CrystalGuardian:recovering(): boolean
	return self._recovering
end

function CrystalGuardian:act(): boolean
	if self._recovering then
		local PinCushion = J.PinCushion
		if self:buff(PinCushion) ~= nil then
			self:buff(PinCushion):detach()
		end
		self:processSwarmIntel(false)
		self:throwItems()
		self.HP = math.min(self.HT, self.HP + 5)
		if J.Dungeon.level.heroFOV[self.pos] then
			self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, "5", J.FloatingText.HEALING)
		end
		if self.HP == self.HT then
			self._recovering = false
			if Class.isA(self.sprite, J.CrystalGuardianSprite) then
				self.sprite:endCrumple()
			end
		end
		self:spend(J.Actor.TICK)
		return true
	end
	return Mob.act(self)
end

function CrystalGuardian:damageRoll(): number
	return J.Random.NormalIntRange(10, 16)
end

function CrystalGuardian:attackSkill(_target: any): number
	return 20
end

function CrystalGuardian:defenseSkill(enemy: any): number
	if self._recovering then
		return 0
	else
		return Mob.defenseSkill(self, enemy)
	end
end

function CrystalGuardian:surprisedBy(enemy: any, attacking: boolean?): boolean
	if attacking == nil then
		attacking = true
	end
	if self._recovering then
		return false
	else
		return Mob.surprisedBy(self, enemy, attacking)
	end
end

function CrystalGuardian:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 10)
end

function CrystalGuardian:reset(): boolean
	return true
end

function CrystalGuardian:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if dmgMulti == nil then
		return self:attack(enemy, 1, 0, 1)
	end
	local Dungeon = J.Dungeon
	--if enemy is hero, and they aren't currently fighting the spire, -100 points
	if enemy == Dungeon.hero then
		local spireNear = false
		for _, m in Dungeon.level.mobs:toArray() do
			if Class.isA(m, J.CrystalSpire) and m.HP ~= m.HT and Dungeon.level:distance(self.pos, m.pos) <= 8 then
				spireNear = true
			end
		end
		if not spireNear then
			J.Statistics.questScores[2] -= 100
		end
	end
	return Mob.attack(self, enemy, dmgMulti, dmgBonus, accMulti)
end

function CrystalGuardian:defenseProc(enemy: any, damage: number): number
	if self._recovering then
		--this triggers before blocking, so the dmg as block-bypassing
		self.sprite:showStatusWithIcon(J.CharSprite.NEGATIVE, tostring(damage), J.FloatingText.PHYS_DMG_NO_BLOCK)
		self.HP = math.max(1, self.HP - damage)
		damage = -1
	end

	return Mob.defenseProc(self, enemy, damage)
end

function CrystalGuardian:isAlive(): boolean
	if self.HP <= 0 then
		self.HP = 1

		for _, b in self:buffs() do
			if not (Class.isA(b, J.Doom) or Class.isA(b, J.Cripple)) then
				b:detach()
			end
		end

		if not self._recovering then
			self._recovering = true
			local Bestiary = J.Bestiary
			Bestiary.setSeen(Class.of(self))
			Bestiary.countEncounter(Class.of(self))
			if self.sprite ~= nil then
				self.sprite:crumple()
			end
		end
	end
	return Mob.isAlive(self)
end

function CrystalGuardian:isInvulnerable(effect: any): boolean
	if self._recovering then
		--while recovering, immune to chars that aren't the hero or spire
		-- this is sort of a hack to prevent allies from attacking downed guardians
		return Mob.isInvulnerable(self, effect)
			or (
				Class.extends(effect, J.Char)
				and not Class.extends(effect, J.Hero)
				and not Class.extends(effect, J.CrystalSpire)
			)
	end
	return Mob.isInvulnerable(self, effect)
end

function CrystalGuardian:spawningWeight(): number
	return 0
end

function CrystalGuardian:speed(): number
	--crystal guardians take up to 4 turns when moving through an enclosed space
	if not J.Dungeon.level.openSpace[self.pos] then
		return math.max(f32(0.25), f32(Mob.speed(self) / f32(4)))
	end
	return Mob.speed(self)
end

function CrystalGuardian:move(step: number, travelling: boolean?)
	if travelling == nil then
		self:move(step, true)
		return
	end
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	Mob.move(self, step, travelling)
	if Dungeon.level.map[self.pos] == Terrain.MINE_CRYSTAL then
		J.Level.set(self.pos, Terrain.EMPTY)
		J.GameScene.updateMap(self.pos)
		if Dungeon.level.heroFOV[self.pos] then
			J.Splash.at(self.pos, 0xFFFFFF, 5)
			J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
		end
		--breaking a crystal costs an extra move, not affected by enclosed spaces though
		self:spend(f32(1 / Mob.speed(self)))
	end
end

function CrystalGuardian:modifyPassable(passable: any): any
	local Dungeon, Terrain, PathFinder = J.Dungeon, J.Terrain, J.PathFinder
	--if we are hunting, we can stomp through crystals, but prefer not to
	if self.state == self.HUNTING and self.target ~= -1 then
		PathFinder.buildDistanceMap(self.target, passable)

		if PathFinder.distance[self.pos] > 2 * Dungeon.level:distance(self.pos, self.target) then
			for i = 0, Dungeon.level:length() - 1 do
				passable[i] = passable[i] or Dungeon.level.map[i] == Terrain.MINE_CRYSTAL
			end
		end
	end
	return passable
end

function CrystalGuardian:beckon(cell: number)
	-- if (state == SLEEPING) do nothing, else super.beckon(cell)
	if self.state ~= self.SLEEPING then
		Mob.beckon(self, cell)
	end
end

-- ---------- CrystalGuardian.Sleeping (protected inner, a Mob.Sleeping) ----------

function Sleeping:awaken(enemyInFOV: boolean)
	local mob = self.mob
	if enemyInFOV then
		local PathFinder = J.PathFinder
		--do not wake up if we see an enemy we can't actually reach
		PathFinder.buildDistanceMap(mob.enemy.pos, J.Dungeon.level.passable)
		if PathFinder.distance[mob.pos] == Jm.INT_MAX then
			return
		end
	end
	Mob.Sleeping.awaken(self, enemyInFOV)
end

CrystalGuardian.SPRITE = "sprite"
CrystalGuardian.RECOVERING = "recovering"

function CrystalGuardian:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(CrystalGuardian.SPRITE, self.spriteClass)
	bundle:put(CrystalGuardian.RECOVERING, self._recovering)
end

function CrystalGuardian:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.spriteClass = bundle:getClass(CrystalGuardian.SPRITE)
	self._recovering = bundle:getBoolean(CrystalGuardian.RECOVERING)
end

return CrystalGuardian
