-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Goo.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The sewers' boss. Its sprite is a GooSprite, whose pumpUp, pumpAttack, spray and triggerEmitters
-- it calls as the original does.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Goo = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Goo", Mob)

local PUMPEDUP = "pumpedup"
local HEALINC = "healinc"

local function bossBar(): any
	return J.BossHealthBar
end

local function bossAssigned(): boolean
	return J.BossHealthBar.isAssigned()
end

local function strongerBosses(): boolean
	return J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES)
end

function Goo:init()
	Mob.init(self)
	self.HT = if strongerBosses() then 120 else 100
	self.HP = self.HT
	self.EXP = 10
	self._defenseSkill = 8
	self.spriteClass = J.GooSprite

	local Property = J.Char.Property
	self._properties:add(Property.BOSS)
	self._properties:add(Property.DEMONIC)
	self._properties:add(Property.ACIDIC)

	self.pumpedUp = 0
	self.healInc = 1
end

function Goo:damageRoll(): number
	local Random = J.Random
	local min = 1
	local max = if self.HP * 2 <= self.HT then 12 else 8
	if self.pumpedUp > 0 then
		self.pumpedUp = 0
		if self.enemy == J.Dungeon.hero then
			local Statistics = J.Statistics
			Statistics.qualifiedForBossChallengeBadge = false
			Statistics.bossScores[0] -= 100
		end
		return Random.NormalIntRange(min * 3, max * 3)
	else
		return Random.NormalIntRange(min, max)
	end
end

function Goo:attackSkill(_target: any): number
	local attack = 10
	if self.HP * 2 <= self.HT then
		attack = 15
	end
	if self.pumpedUp > 0 then
		attack *= 2
	end
	return attack
end

function Goo:defenseSkill(enemy: any): number
	return Jm.toInt(Mob.defenseSkill(self, enemy) * (if self.HP * 2 <= self.HT then 1.5 else 1))
end

function Goo:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 2)
end

function Goo:act(): boolean
	local Dungeon = J.Dungeon

	if self.state ~= self.HUNTING and self.pumpedUp > 0 then
		self.pumpedUp = 0
		self.sprite:idle()
	end

	if not self.flying and Dungeon.level.water[self.pos] and self.HP < self.HT then
		self.HP += self.healInc
		J.Statistics.qualifiedForBossChallengeBadge = false

		local lock = Dungeon.hero:buff(J.LockedFloor)
		if lock ~= nil then
			if strongerBosses() then
				lock:removeTime(self.healInc)
			else
				lock:removeTime(f32(self.healInc * f32(1.5)))
			end
		end

		if Dungeon.level.heroFOV[self.pos] then
			self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(self.healInc), J.FloatingText.HEALING)
		end
		if strongerBosses() and self.healInc < 3 then
			self.healInc += 1
		end
		if self.HP * 2 > self.HT then
			bossBar().bleed(false)
			self.sprite:spray(false)
			self.HP = math.min(self.HP, self.HT)
		end
	else
		self.healInc = 1
	end

	if self.state ~= self.SLEEPING then
		Dungeon.level:seal()
	end

	return Mob.act(self)
end

function Goo:canAttack(enemy: any): boolean
	if self.pumpedUp > 0 then
		local Ballistica = J.Ballistica
		local params = bit32.bor(Ballistica.STOP_TARGET, Ballistica.STOP_SOLID, Ballistica.IGNORE_SOFT_SOLID)
		--we check both from and to in this case as projectile logic isn't always symmetrical.
		--this helps trim out BS edge-cases
		return J.Dungeon.level:distance(enemy.pos, self.pos) <= 2
			and Class.make(Ballistica, self.pos, enemy.pos, params).collisionPos == enemy.pos
			and Class.make(Ballistica, enemy.pos, self.pos, params).collisionPos == self.pos
	else
		return Mob.canAttack(self, enemy)
	end
end

function Goo:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)
	if J.Random.Int(3) == 0 then
		local Ooze = J.Ooze
		J.Buff.affect(enemy, Ooze):set(Ooze.DURATION)
		enemy.sprite:burst(0x000000, 5)
	end

	if self.pumpedUp > 0 then
		J.PixelScene.shake(3, f32(0.2))
	end

	return damage
end

function Goo:updateSpriteState()
	Mob.updateSpriteState(self)

	if self.pumpedUp > 0 then
		self.sprite:pumpUp(self.pumpedUp)
	end
end

function Goo:doAttack(enemy: any): boolean
	local Dungeon = J.Dungeon
	if self.pumpedUp == 1 then
		self.pumpedUp += 1
		self.sprite:pumpUp(self.pumpedUp)

		self:spend(self:attackDelay())

		return true
	elseif self.pumpedUp >= 2 or J.Random.Int(if self.HP * 2 <= self.HT then 2 else 5) > 0 then
		local visible = Dungeon.level.heroFOV[self.pos]

		if visible then
			if self.pumpedUp >= 2 then
				self.sprite:pumpAttack()
			else
				self.sprite:attack(enemy.pos)
			end
		else
			if self.pumpedUp >= 2 then
				self.sprite:triggerEmitters()
			end
			self:attack(enemy)
			J.Invisibility.dispel(self)
			self:spend(self:attackDelay())
		end

		return not visible
	else
		if strongerBosses() then
			self.pumpedUp += 2
			--don't want to overly punish players with slow move or attack speed
			self:spend(J.GameMath.gate(self:attackDelay(), math.ceil(enemy:cooldown()), f32(3 * self:attackDelay())))
		else
			self.pumpedUp += 1
			self:spend(self:attackDelay())
		end

		self.sprite:pumpUp(self.pumpedUp)

		if Dungeon.level.heroFOV[self.pos] then
			local Messages = J.Messages
			self.sprite:showStatus(J.CharSprite.WARNING, Messages.get(self, "!!!"))
			J.GLog.n(Messages.get(self, "pumpup"))
		end

		return true
	end
end

-- attack(enemy) and attack(enemy, dmgMulti, dmgBonus, accMulti) (docs/PORTING.md section 9)
function Goo:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if dmgMulti == nil then
		return self:attack(enemy, 1, 0, 1)
	end
	local result = Mob.attack(self, enemy, dmgMulti, dmgBonus, accMulti)
	if self.pumpedUp > 0 then
		self.pumpedUp = 0
		if enemy == J.Dungeon.hero then
			local Statistics = J.Statistics
			Statistics.qualifiedForBossChallengeBadge = false
			Statistics.bossScores[0] -= 100
		end
	end
	return result
end

function Goo:getCloser(target: number): boolean
	if self.pumpedUp ~= 0 then
		self.pumpedUp = 0
		self.sprite:idle()
	end
	return Mob.getCloser(self, target)
end

function Goo:getFurther(target: number): boolean
	if self.pumpedUp ~= 0 then
		self.pumpedUp = 0
		self.sprite:idle()
	end
	return Mob.getFurther(self, target)
end

function Goo:damage(dmg: number, src: any)
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	if not bossAssigned() then
		bossBar().assignBoss(self)
		Dungeon.level:seal()
	end
	local bleeding = (self.HP * 2 <= self.HT)
	Mob.damage(self, dmg, src)
	if (self.HP * 2 <= self.HT) and not bleeding then
		bossBar().bleed(true)
		self.sprite:showStatus(J.CharSprite.WARNING, Messages.get(self, "enraged"))
		self.sprite:spray(true)
		self:yell(Messages.get(self, "gluuurp"))
	end
	local lock = Dungeon.hero:buff(J.LockedFloor)
	if lock ~= nil and not self:isImmune(Class.of(src)) and not self:isInvulnerable(Class.of(src)) then
		if strongerBosses() then
			lock:addTime(dmg)
		else
			lock:addTime(f32(dmg * f32(1.5)))
		end
	end
end

function Goo:die(cause: any)
	local Dungeon = J.Dungeon
	local Random = J.Random
	local Statistics = J.Statistics
	local Badges = J.Badges

	Mob.die(self, cause)

	Dungeon.level:unseal()

	J.GameScene.bossSlain()
	local WornKey = J.WornKey
	Dungeon.level:drop(Class.make(WornKey, Dungeon.depth), self.pos).sprite:drop()

	--60% chance of 2 blobs, 30% chance of 3, 10% chance for 4. Average of 2.5
	local blobs = Random.chances(J.JArray.of(0, 0, 6, 3, 1))
	local GooBlob = J.GooBlob
	for _ = 0, blobs - 1 do
		local ofs
		repeat
			ofs = J.PathFinder.NEIGHBOURS8[Random.Int(8)]
		until Dungeon.level.passable[self.pos + ofs]
		Dungeon.level:drop(Class.make(GooBlob), self.pos + ofs).sprite:drop(self.pos)
	end

	Badges.validateBossSlain()
	if Statistics.qualifiedForBossChallengeBadge then
		Badges.validateBossChallengeCompleted()
	end
	Statistics.bossScores[0] += 1000

	self:yell(J.Messages.get(self, "defeated"))
end

function Goo:notice()
	Mob.notice(self)
	if not bossAssigned() then
		bossBar().assignBoss(self)
		J.Dungeon.level:seal()
		self:yell(J.Messages.get(self, "notice"))
		local GhostHero = J.DriedRose.GhostHero
		for _, ch in J.Actor.chars() do
			if Class.isA(ch, GhostHero) then
				ch:sayBoss()
			end
		end
	end
end

function Goo:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)

	bundle:put(PUMPEDUP, self.pumpedUp)
	bundle:put(HEALINC, self.healInc)
end

function Goo:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)

	self.pumpedUp = bundle:getInt(PUMPEDUP)
	if self.state ~= self.SLEEPING then
		bossBar().assignBoss(self)
	end
	if self.HP * 2 <= self.HT then
		bossBar().bleed(true)
	end

	self.healInc = bundle:getInt(HEALINC)
end

return Goo
