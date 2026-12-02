-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/Elemental.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Abstract in Java (meleeProc and rangedProc), with its nested FireElemental, NewbornFireElemental,
-- AllyNewBornElemental, FrostElemental, ShockElemental and ChaosElemental (Elemental.FireElemental
-- and so on). The field initializer rangedCooldown draws from the generator when an elemental is
-- made, as Java's does, after the first initializer block. Checked by
-- tests/spec/prison_mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Mob = J.Mob
local Elemental = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Elemental", Mob)

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.Elemental$"

function Elemental:init()
	Mob.init(self)
	self.HT = 60
	self.HP = self.HT
	self._defenseSkill = 20

	self.EXP = 10
	self.maxLvl = 20

	self.flying = true

	self.summonedALly = false

	self.rangedCooldown = J.Random.NormalIntRange(3, 5)

	self.harmfulBuffs = Class.make(J.ArrayList)
end

-- Math.max(2, 1 + Dungeon.scalingDepth()/5)
local function regionScale(): number
	return math.max(2, (1 + J.Dungeon.scalingDepth() // 5))
end

function Elemental:damageRoll(): number
	if not self.summonedALly then
		return J.Random.NormalIntRange(20, 25)
	else
		local scale = regionScale()
		return J.Random.NormalIntRange(5 * scale, 5 + 5 * scale)
	end
end

function Elemental:attackSkill(_target: any): number
	if not self.summonedALly then
		return 25
	else
		local scale = regionScale()
		return 5 + 5 * scale
	end
end

function Elemental:setSummonedALly()
	self.summonedALly = true
	--sewers are prison are equivalent, otherwise scales as normal (2/2/3/4/5)
	local scale = regionScale()
	self._defenseSkill = 5 * scale
	self.HT = 15 * scale
end

function Elemental:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 5)
end

function Elemental:act(): boolean
	if self.state == self.HUNTING then
		self.rangedCooldown -= 1
	end

	return Mob.act(self)
end

function Elemental:die(cause: any)
	self.flying = false
	Mob.die(self, cause)
end

function Elemental:canAttack(enemy: any): boolean
	if Mob.canAttack(self, enemy) then
		return true
	else
		local Ballistica = J.Ballistica
		return self.rangedCooldown < 0
			and Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos == enemy.pos
	end
end

function Elemental:doAttack(enemy: any): boolean
	local Ballistica = J.Ballistica
	if
		J.Dungeon.level:adjacent(self.pos, enemy.pos)
		or self.rangedCooldown > 0
		or Class.make(Ballistica, self.pos, enemy.pos, Ballistica.MAGIC_BOLT).collisionPos ~= enemy.pos
	then
		return Mob.doAttack(self, enemy)
	else
		if self.sprite ~= nil and (self.sprite.visible or enemy.sprite.visible) then
			self.sprite:zap(enemy.pos)
			return false
		else
			self:zap()
			return true
		end
	end
end

function Elemental:attackProc(enemy: any, damage: number): number
	damage = Mob.attackProc(self, enemy, damage)
	self:meleeProc(enemy, damage)

	return damage
end

function Elemental:zap()
	self:spend(1)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	if J.Char.hit(self, enemy, true) then
		self:rangedProc(enemy)
	else
		enemy.sprite:showStatus(J.CharSprite.NEUTRAL, enemy:defenseVerb())
	end

	self.rangedCooldown = J.Random.NormalIntRange(3, 5)
end

function Elemental:onZapComplete()
	self:zap()
	self:next()
end

function Elemental:add(buff: any): boolean
	if self.harmfulBuffs:contains(Class.of(buff)) then
		self:damage(J.Random.NormalIntRange(self.HT // 2, self.HT * 3 // 5), buff)
		return false
	else
		return Mob.add(self, buff)
	end
end

function Elemental:meleeProc(_enemy: any, _damage: number)
	error("Elemental.meleeProc is abstract", 2)
end

function Elemental:rangedProc(_enemy: any)
	error("Elemental.rangedProc is abstract", 2)
end

local COOLDOWN = "cooldown"
local SUMMONED_ALLY = "summoned_ally"

function Elemental:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(COOLDOWN, self.rangedCooldown)
	bundle:put(SUMMONED_ALLY, self.summonedALly)
end

function Elemental:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	if bundle:contains(COOLDOWN) then
		self.rangedCooldown = bundle:getInt(COOLDOWN)
	end
	self.summonedALly = bundle:getBoolean(SUMMONED_ALLY)
	if self.summonedALly then
		self:setSummonedALly()
	end
end

-- Splash at the enemy, in the elemental's blood colour, when the enemy is seen
local function splash(self: any, enemy: any)
	if enemy.sprite.visible then
		J.Splash.at(enemy.sprite:center(), self.sprite:blood(), 5)
	end
end

-- ---------- Elemental.FireElemental (public static) ----------

local FireElemental = Class.new(PREFIX .. "FireElemental", Elemental)
Elemental.FireElemental = FireElemental

function FireElemental:init()
	Elemental.init(self)
	self.spriteClass = J.ElementalSprite.Fire

	self.loot = J.PotionOfLiquidFlame
	self._lootChance = f32(1 / f32(8))

	self._properties:add(J.Char.Property.FIERY)

	self.harmfulBuffs:add(J.Frost)
	self.harmfulBuffs:add(J.Chill)
end

function FireElemental:meleeProc(enemy: any, _damage: number)
	if J.Random.Int(2) == 0 and not J.Dungeon.level.water[enemy.pos] then
		J.Buff.affect(enemy, J.Burning):reignite(enemy)
		splash(self, enemy)
	end
end

function FireElemental:rangedProc(enemy: any)
	if not J.Dungeon.level.water[enemy.pos] then
		J.Buff.affect(enemy, J.Burning):reignite(enemy, 4)
	end
	splash(self, enemy)
end

-- ---------- Elemental.NewbornFireElemental (public static) ----------
--used in wandmaker quest, a fire elemental with lower ACC/EVA/DMG, no on-hit fire
-- and a unique 'fireball' style ranged attack, which can be dodged

local NewbornFireElemental = Class.new(PREFIX .. "NewbornFireElemental", FireElemental)
Elemental.NewbornFireElemental = NewbornFireElemental

function NewbornFireElemental:init()
	FireElemental.init(self)
	self.spriteClass = J.ElementalSprite.NewbornFire

	self._defenseSkill = 12

	self._properties:add(J.Char.Property.MINIBOSS)

	self.targetingPos = -1
end

-- Ballistica.STOP_SOLID | Ballistica.STOP_TARGET
local function solidOrTarget(): number
	local Ballistica = J.Ballistica
	return bit32.bor(Ballistica.STOP_SOLID, Ballistica.STOP_TARGET)
end

function NewbornFireElemental:act(): boolean
	--fire a charged attack instead of any other action, as long as it is possible to do so
	if self.targetingPos ~= -1 and self.state == self.HUNTING then
		--account for bolt hitting walls, in case position suddenly changed
		self.targetingPos = Class.make(J.Ballistica, self.pos, self.targetingPos, solidOrTarget()).collisionPos
		if self.sprite ~= nil and (self.sprite.visible or J.Dungeon.level.heroFOV[self.targetingPos]) then
			self.sprite:zap(self.targetingPos)
			return false
		else
			self:zap()
			return true
		end
	else
		if self.state ~= self.HUNTING then
			self.targetingPos = -1
		end

		return FireElemental.act(self)
	end
end

function NewbornFireElemental:canAttack(enemy: any): boolean
	if FireElemental.canAttack(self, enemy) then
		return true
	else
		return self.rangedCooldown < 0
			and Class.make(J.Ballistica, self.pos, enemy.pos, solidOrTarget()).collisionPos == enemy.pos
	end
end

function NewbornFireElemental:doAttack(enemy: any): boolean
	local Dungeon, Ballistica, PathFinder = J.Dungeon, J.Ballistica, J.PathFinder
	if self.rangedCooldown > 0 then
		return FireElemental.doAttack(self, enemy)
	elseif Class.make(Ballistica, self.pos, enemy.pos, solidOrTarget()).collisionPos == enemy.pos then
		--set up an attack for next turn
		local candidates = Class.make(J.ArrayList)
		for _, i in PathFinder.NEIGHBOURS8 do
			local target = enemy.pos + i
			if
				target ~= self.pos
				and Class.make(Ballistica, self.pos, target, solidOrTarget()).collisionPos == target
			then
				candidates:add(target)
			end
		end

		if not candidates:isEmpty() then
			self.targetingPos = J.Random.element(candidates)

			local delay = J.GameMath.gate(
				self:attackDelay(),
				Jm.toInt(math.ceil(Dungeon.hero:cooldown())),
				f32(3 * self:attackDelay())
			)

			for _, i in PathFinder.NEIGHBOURS9 do
				if not Dungeon.level.solid[self.targetingPos + i] then
					J.GameScene.targetedCell(self.targetingPos + i, delay)
				end
			end

			J.GLog.n(J.Messages.get(self, "charging"))
			self:spend(delay)
			Dungeon.hero:interrupt()
			return true
		else
			self.rangedCooldown = 1
			return FireElemental.doAttack(self, enemy)
		end
	else
		if self.sprite ~= nil and (self.sprite.visible or Dungeon.level.heroFOV[self.targetingPos]) then
			self.sprite:zap(self.targetingPos)
			return false
		else
			self:zap()
			return true
		end
	end
end

function NewbornFireElemental:zap()
	local Dungeon, Blob, GameScene = J.Dungeon, J.Blob, J.GameScene
	if self.targetingPos ~= -1 then
		self:spend(1)

		J.Invisibility.dispel(self)

		for _, i in J.PathFinder.NEIGHBOURS9 do
			local cell = self.targetingPos + i
			if not Dungeon.level.solid[cell] then
				J.CellEmitter.get(cell):burst(J.ElmoParticle.FACTORY, 5)
				if Dungeon.level.water[cell] then
					GameScene.add(Blob.seed(cell, 2, J.Fire))
				else
					GameScene.add(Blob.seed(cell, 8, J.Fire))
				end

				local target = J.Actor.findChar(cell)
				if target ~= nil and target ~= self then
					J.Buff.affect(target, J.Burning):reignite(target)
					if target == Dungeon.hero then
						J.Statistics.questScores[1] -= 200
					end
				end
			end
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	end

	self.targetingPos = -1
	self.rangedCooldown = J.Random.NormalIntRange(3, 5)
end

function NewbornFireElemental:attackSkill(target: any): number
	if not self.summonedALly then
		return 15
	else
		return FireElemental.attackSkill(self, target)
	end
end

function NewbornFireElemental:damageRoll(): number
	if not self.summonedALly then
		return J.Random.NormalIntRange(10, 12)
	else
		return FireElemental.damageRoll(self)
	end
end

function NewbornFireElemental:meleeProc(enemy: any, damage: number)
	--no fiery on-hit unless it is an ally summon
	if self.summonedALly then
		FireElemental.meleeProc(self, enemy, damage)
	end
end

function NewbornFireElemental:die(cause: any)
	local Dungeon = J.Dungeon
	FireElemental.die(self, cause)
	if self.alignment == J.Char.Alignment.ENEMY then
		Dungeon.level:drop(Class.make(J.Embers), self.pos).sprite:drop()
		--assign score here as player may choose to keep the embers
		J.Statistics.questScores[1] += 2000
		J.Game.runOnRenderThread(function()
			J.Music.INSTANCE:fadeOut(1, function()
				if Dungeon.level ~= nil then
					Dungeon.level:playLevelMusic()
				end
			end)
		end)
	end
end

function NewbornFireElemental:reset(): boolean
	return not self.summonedALly
end

function NewbornFireElemental:description(): string
	local desc = FireElemental.description(self)

	if self.summonedALly then
		desc ..= " " .. J.Messages.get(self, "desc_ally")
	else
		desc ..= " " .. J.Messages.get(self, "desc_boss")
	end

	return desc
end

local TARGETING_POS = "targeting_pos"

function NewbornFireElemental:storeInBundle(bundle: any)
	FireElemental.storeInBundle(self, bundle)
	bundle:put(TARGETING_POS, self.targetingPos)
end

function NewbornFireElemental:restoreFromBundle(bundle: any)
	FireElemental.restoreFromBundle(self, bundle)
	self.targetingPos = bundle:getInt(TARGETING_POS)
end

-- ---------- Elemental.AllyNewBornElemental (public static) ----------
--not a miniboss, no ranged attack, otherwise a newborn elemental

local AllyNewBornElemental = Class.new(PREFIX .. "AllyNewBornElemental", NewbornFireElemental)
Elemental.AllyNewBornElemental = AllyNewBornElemental

function AllyNewBornElemental:init()
	NewbornFireElemental.init(self)
	self.rangedCooldown = Jm.INT_MAX

	self._properties:remove(J.Char.Property.MINIBOSS)
end

-- ---------- Elemental.FrostElemental (public static) ----------

local FrostElemental = Class.new(PREFIX .. "FrostElemental", Elemental)
Elemental.FrostElemental = FrostElemental

function FrostElemental:init()
	Elemental.init(self)
	self.spriteClass = J.ElementalSprite.Frost

	self.loot = J.PotionOfFrost
	self._lootChance = f32(1 / f32(8))

	self._properties:add(J.Char.Property.ICY)

	self.harmfulBuffs:add(J.Burning)
end

function FrostElemental:meleeProc(enemy: any, _damage: number)
	if J.Random.Int(3) == 0 or J.Dungeon.level.water[enemy.pos] then
		J.Freezing.freeze(enemy.pos)
		splash(self, enemy)
	end
end

function FrostElemental:rangedProc(enemy: any)
	J.Freezing.freeze(enemy.pos)
	splash(self, enemy)
end

-- ---------- Elemental.ShockElemental (public static) ----------

local ShockElemental = Class.new(PREFIX .. "ShockElemental", Elemental)
Elemental.ShockElemental = ShockElemental

function ShockElemental:init()
	Elemental.init(self)
	self.spriteClass = J.ElementalSprite.Shock

	self.loot = J.ScrollOfRecharging
	self._lootChance = f32(1 / f32(4))

	self._properties:add(J.Char.Property.ELECTRIC)
end

function ShockElemental:meleeProc(enemy: any, damage: number)
	local Dungeon, Shocking = J.Dungeon, J.Shocking
	local affected = Class.make(J.ArrayList)
	local arcs = Class.make(J.ArrayList)
	Shocking.arc(self, enemy, 2, affected, arcs)

	if not Dungeon.level.water[enemy.pos] then
		affected:remove(enemy)
	end

	for _, ch in affected do
		ch:damage(Jm.round(f32(damage * f32(0.4))), Class.make(Shocking))
		if ch == Dungeon.hero and not ch:isAlive() then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
			local Messages = J.Messages
			J.GLog.n(Messages.capitalize(Messages.get(J.Char, "kill", self:name())))
		end
	end

	local visible = self.sprite.visible or enemy.sprite.visible
	for _, ch in affected do
		if ch.sprite.visible then
			visible = true
		end
	end

	if visible then
		self.sprite.parent:addToFront(Class.make(J.Lightning, arcs, nil))
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end
end

function ShockElemental:rangedProc(enemy: any)
	local Blindness = J.Blindness
	J.Buff.affect(enemy, Blindness, f32(Blindness.DURATION / f32(2)))
	if enemy == J.Dungeon.hero then
		J.GameScene.flash(0x80FFFFFF)
	end
end

-- ---------- Elemental.ChaosElemental (public static) ----------

local ChaosElemental = Class.new(PREFIX .. "ChaosElemental", Elemental)
Elemental.ChaosElemental = ChaosElemental

function ChaosElemental:init()
	Elemental.init(self)
	self.spriteClass = J.ElementalSprite.Chaos

	self.loot = J.ScrollOfTransmutation
	self._lootChance = 1
end

function ChaosElemental:meleeProc(enemy: any, _damage: number)
	local Ballistica = J.Ballistica
	local aim = Class.make(Ballistica, self.pos, enemy.pos, Ballistica.STOP_TARGET)
	--TODO shortcutting the fx seems fine for now but may cause problems with new cursed effects
	--of course, not shortcutting it means actor ordering issues =S
	J.CursedWand.randomValidEffect(nil, self, aim, false):effect(nil, self, aim, false)
end

function ChaosElemental:zap()
	self:spend(1)

	J.Invisibility.dispel(self)
	local enemy = self.enemy
	--skips accuracy check, always hits
	self:rangedProc(enemy)

	self.rangedCooldown = J.Random.NormalIntRange(3, 5)
end

function ChaosElemental:onZapComplete()
	self:zap()
	--next(); triggers after wand effect
end

function ChaosElemental:rangedProc(enemy: any)
	local Ballistica = J.Ballistica
	J.CursedWand.cursedZap(nil, self, Class.make(Ballistica, self.pos, enemy.pos, Ballistica.STOP_TARGET), function()
		self:next()
	end)
end

function Elemental.random(): any
	local altChance = f32(f32(1 / f32(50)) * J.RatSkull.exoticChanceMultiplier())
	local Random = J.Random
	if Random.Float() < altChance then
		return ChaosElemental
	end

	local roll = Random.Float()
	if roll < f32(0.4) then
		return FireElemental
	elseif roll < f32(0.8) then
		return FrostElemental
	else
		return ShockElemental
	end
end

return Elemental
