-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/mobs/quest/vault/VaultBossElemental.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class with its nested ElementalForm (enum), PinCushionRemover, FireWall, FrostResist,
-- FrostCone, FrostVortex, ShockResist and LightningChase. The field `form` shares its name with no
-- method and keeps it; Java's sprite() is Mob's sprite_(). The private static
-- LightningChase.lastSFXTime is LightningChase.lastSFXTime. Int compound assignments with a float
-- (`envAttackCooldown -= dmgTaken/24f`) cast back to int toward zero, as Java's do.
-- `java.util.Collections.shuffle` is J.Collections.shuffle (docs/PORTING.md section 4).
-- Checked against the compiled original by tests/spec/vault_mobs.spec.luau
-- (tools/oracle/VaultMobsOracle.java).

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm
local f32 = Jm.f32

local abs, min, max, ceil = math.abs, math.min, math.max, math.ceil

local Mob = J.Mob
local Buff = J.Buff
local VaultBossElemental =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultBossElemental", Mob)

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.actors.mobs.quest.vault.VaultBossElemental$"

local ElementalForm = J.JEnum.new(PREFIX .. "ElementalForm", {
	"FIRE",
	"FROST",
	"SHOCK",
	"UNSTABLE", --currently unused
})
VaultBossElemental.ElementalForm = ElementalForm

function VaultBossElemental:init()
	Mob.init(self)
	local Random = J.Random

	self.HT = 600
	self.HP = self.HT
	self.spriteClass = J.VaultBossElementalSprite

	self.EXP = 30
	self._defenseSkill = 20

	self._properties:add(J.Char.Property.BOSS)

	self.form = nil :: any --only initially
	self.formChances = JArray.of(2, 2, 2) --up to 2 uses of each form per fight

	self.envAttackCooldown = Random.NormalIntRange(10, 15)
	self.spAttackCooldown = Random.NormalIntRange(6, 10)
	self.spTargetCell = -1

	self.lastEnemyPos = -1 --used for tracking targeting on some attacks

	self.weakAnnounced = false

	self.lightningOfs = 0

	-- the constructor's body
	self.form = ElementalForm.values()[Random.Int(3)]
	self.formChances[self.form:ordinal()] -= 1
end

function VaultBossElemental:damageRoll(): number
	--frost form does less melee damage, as you're meant to fight it up-close
	if self.form == ElementalForm.FROST then
		return J.Random.NormalIntRange(15, 20)
	else
		return J.Random.NormalIntRange(20, 25)
	end
end

function VaultBossElemental:attackSkill(_target: any): number
	return 28
end

function VaultBossElemental:drRoll(): number
	return Mob.drRoll(self) + J.Random.NormalIntRange(0, 10)
end

function VaultBossElemental:defenseSkill(enemy: any): number
	local Hero, MissileWeapon = J.Hero, J.MissileWeapon
	if
		self.form == ElementalForm.FIRE
		and Class.isA(enemy, Hero)
		and Class.isA(enemy.belongings:attackingWeapon(), MissileWeapon)
		and not J.Dungeon.level:adjacent(self.pos, enemy.pos)
	then
		--always gets hit by a thrown weapon attack when not adjacent
		return 0
	elseif
		self.form == ElementalForm.FROST
		and Class.isA(enemy, Hero)
		and Class.isA(enemy.belongings:attackingWeapon(), J.MeleeWeapon)
	then
		--halved evasion in frost form vs. melee attacks
		return Jm.idiv(Mob.defenseSkill(self, enemy), 2)
	else
		return Mob.defenseSkill(self, enemy)
	end
end

function VaultBossElemental:changeForm()
	local Random = J.Random
	local newForm
	repeat
		newForm = ElementalForm.values()[Random.chances(self.formChances)]
	until newForm ~= self.form
	self.formChances[newForm:ordinal()] -= 1
	self:setElementalForm(newForm)
end

function VaultBossElemental:curForm(): any
	return self.form
end

function VaultBossElemental:setElementalForm(form: any)
	local Sample, Assets = J.Sample, J.Assets
	--always remove pincushion as we're either leaving or entering frost form
	Buff.affect(self, VaultBossElemental.PinCushionRemover).preferGrouping = self.form == ElementalForm.FIRE

	self.form = form
	local wasTurned = self.sprite.flipHorizontal

	self.sprite:updateForm()
	J.AttackIndicator.target(self)
	local e = self.sprite:emitter()
	if form == ElementalForm.FIRE then
		e:burst(J.FlameParticle.FACTORY, 50)
		Sample.INSTANCE:play(Assets.Sounds.BURNING, 2)

		for _, b in self:buffs() do
			if Class.isA(b, J.Chill) or Class.isA(b, J.Frost) then
				b:detach()
			end
		end
	elseif form == ElementalForm.FROST then
		e:burst(J.MagicMissile.MagicParticle.FACTORY, 50)
		Sample.INSTANCE:play(Assets.Sounds.GAS, 2)

		for _, b in self:buffs() do
			if Class.isA(b, J.Burning) then
				b:detach()
			end
		end
	elseif form == ElementalForm.SHOCK then
		e:burst(J.SparkParticle.FACTORY, 50)
		Sample.INSTANCE:play(Assets.Sounds.LIGHTNING, 2)
	end

	--don't want to follow through now that form changed, so force a new sp attack instead
	if self.spTargetCell ~= -1 then
		self.spTargetCell = -1
		self.spAttackCooldown = 0
	end

	--significantly reduce environment attack cooldown
	self.envAttackCooldown = Jm.idiv(self.envAttackCooldown, 2)

	self.sprite.flipHorizontal = wasTurned
	J.BossHealthBar.assignBoss(self, true)
	self.weakAnnounced = false
end

function VaultBossElemental:aggro(ch: any)
	Mob.aggro(self, ch)
	self.enemySeen = true --to prevent opening surprise attack
end

function VaultBossElemental:act(): boolean
	local Dungeon, Random = J.Dungeon, J.Random
	--i.e. right after loading a save
	if self.enemy == nil then
		if self.fieldOfView == nil or self.fieldOfView.length ~= Dungeon.level:length() then
			self.fieldOfView = JArray.new(Dungeon.level:length(), false)
			Dungeon.level:updateFieldOfView(self, self.fieldOfView)
		end
		self:chooseEnemy()
	end

	if self.spTargetCell ~= -1 and self.paralysed == 0 and self.enemy ~= nil then
		if self.sprite ~= nil and (self.sprite.visible or self.enemy.sprite.visible) then
			self.sprite:zap(self.spTargetCell)
			self.lastEnemyPos = self.enemy.pos
			return false
		else
			self:zap()
			self.lastEnemyPos = self.enemy.pos
			return true
		end
	end

	self.spAttackCooldown -= 1
	self.envAttackCooldown -= 1
	if self.state == self.HUNTING and self.paralysed == 0 and self.enemy ~= nil then
		if self.spAttackCooldown <= 0 then
			self:spend(J.GameMath.gate(self:attackDelay(), ceil(Dungeon.hero:cooldown()), f32(3 * self:attackDelay())))
			if self.form == ElementalForm.FIRE then
				self:setupFireBall(self.enemy)
			elseif self.form == ElementalForm.FROST then
				self:setupFrostCone(self.enemy)
			elseif self.form == ElementalForm.SHOCK then
				self:setupLightningBolt(self.enemy)
			end

			Dungeon.hero:interrupt()
			self.lastEnemyPos = self.enemy.pos
			return true
		elseif self.envAttackCooldown <= 0 then
			self:spend(J.Actor.TICK)
			if self.form == ElementalForm.FIRE then
				self:setupFireWall()
			elseif self.form == ElementalForm.FROST then
				self:setupFrostVortex()
			elseif self.form == ElementalForm.SHOCK then
				self:setupLightningChase()
			end
			--not an actual attack, do nothing
			self.sprite:operate(self.enemy.pos)
			self.envAttackCooldown = Random.NormalIntRange(10, 15)
			--shock form gets faster abilities
			if self.form == ElementalForm.SHOCK then
				self.envAttackCooldown = Jm.toInt(f32(self.envAttackCooldown * f32(0.67)))
			end

			Dungeon.hero:interrupt()
			self.lastEnemyPos = self.enemy.pos
			return true
		end
	end

	local lastState = self.state
	local result = Mob.act(self)

	--if state changed from wandering to hunting, we haven't acted yet, don't update.
	if not (lastState == self.WANDERING and self.state == self.HUNTING) then
		if self.enemy ~= nil then
			self.lastEnemyPos = self.enemy.pos
		else
			self.lastEnemyPos = Dungeon.hero.pos
		end
	end

	return result
end

function VaultBossElemental:zap()
	self:spend(J.Actor.TICK)

	J.Invisibility.dispel(self)
	if self.form == ElementalForm.FIRE then
		self:doFireBall(self.spTargetCell)
	elseif self.form == ElementalForm.FROST then
		self:doFrostCone(self.spTargetCell)
	elseif self.form == ElementalForm.SHOCK then
		self:doLightningBolt(self.spTargetCell)
	end

	self.spAttackCooldown = J.Random.NormalIntRange(6, 10)
	--shock form gets faster abilities
	if self.form == ElementalForm.SHOCK then
		self.spAttackCooldown = Jm.toInt(f32(self.spAttackCooldown * f32(0.67)))
	end
	self.spTargetCell = -1
end

function VaultBossElemental:onZapComplete()
	self:zap()
	self:next()
end

function VaultBossElemental:defenseProc(enemy: any, damage: number): number
	local Dungeon = J.Dungeon
	if
		self.form == ElementalForm.SHOCK
		and enemy == Dungeon.hero
		and not Class.isA(Dungeon.hero.belongings:attackingWeapon(), J.MissileWeapon)
	then
		enemy.sprite.parent:addToFront(Class.make(J.Lightning, self.sprite:center(), enemy.sprite:center(), nil))
		enemy:damage(J.Random.IntRange(5, 10), Class.make(J.Shocking))
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
		J.PixelScene.shake(2, f32(0.3))
		enemy.sprite:centerEmitter():burst(J.SparkParticle.FACTORY, 3)
		enemy.sprite:flash()
		if not enemy:isAlive() then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self)
		else
			J.GLog.w(J.Messages.get(self, "shock_resist"))
		end
	end
	return Mob.defenseProc(self, enemy, damage)
end

function VaultBossElemental:damage(dmg: number, src: any)
	local Dungeon, Messages, GLog = J.Dungeon, J.Messages, J.GLog
	local Sample, Assets = J.Sample, J.Assets
	local AntiMagic, MissileWeapon = J.AntiMagic, J.MissileWeapon
	--fire form is resistant to magic and weak to thrown weapons
	if self.form == ElementalForm.FIRE then
		if AntiMagic.RESISTS:contains(Class.of(src)) then
			dmg = Jm.idiv(dmg, 4)
			--prompts faster attacks, only do this if it's from the hero
			if Class.isA(src, J.Wand) or Class.isA(src, J.ClericSpell) then
				GLog.w(Messages.get(self, "fire_resist"))
				self.spAttackCooldown -= 3
				self.envAttackCooldown -= 5
			end
		elseif src == Dungeon.hero and Class.isA(Dungeon.hero.belongings:attackingWeapon(), MissileWeapon) then
			if not self.weakAnnounced then
				GLog.p(Messages.get(self, "fire_weak"))
				self.weakAnnounced = true
			end
			Sample.INSTANCE:play(Assets.Sounds.HIT_STRONG)
			dmg += 10
		end
	--frost form is resistant to thrown weapons and weak to melee (only from the hero though!)
	elseif self.form == ElementalForm.FROST then
		if src == Dungeon.hero and Class.isA(Dungeon.hero.belongings:attackingWeapon(), MissileWeapon) then
			GLog.w(Messages.get(self, "frost_resist"))
			--penalty is that the weapon sticks
			dmg = Jm.idiv(dmg, 4)
		elseif src == Dungeon.hero and not Class.isA(Dungeon.hero.belongings:attackingWeapon(), MissileWeapon) then
			if not self.weakAnnounced then
				GLog.p(Messages.get(self, "frost_weak"))
				self.weakAnnounced = true
			end
			Sample.INSTANCE:play(Assets.Sounds.HIT_STRONG)
			dmg += 10
		end
	--shock form is resistant to melee and weak to magic
	elseif self.form == ElementalForm.SHOCK then
		if AntiMagic.RESISTS:contains(Class.of(src)) then
			if not self.weakAnnounced then
				GLog.p(Messages.get(self, "shock_weak"))
				self.weakAnnounced = true
			end
			--all wands get a little charge
			if Class.isA(src, J.Wand) or Class.isA(src, J.ClericSpell) then
				Dungeon.hero.belongings:charge(f32(0.2))
			end
			Sample.INSTANCE:play(Assets.Sounds.HIT_STRONG)
			dmg += 10
		elseif
			Class.isA(src, J.Char)
			and not (src == Dungeon.hero and Class.isA(Dungeon.hero.belongings:attackingWeapon(), MissileWeapon))
		then
			--resisted text already in defenseproc, as well as shock penalty (only for the hero)
			dmg = Jm.idiv(dmg, 4)
		end
	end

	local hpBracket = Jm.idiv(self.HT, 5) --120 HP
	local curbracket = ceil(f32(self.HP / hpBracket))

	local preHP = self.HP
	Mob.damage(self, dmg, src)

	local dmgTaken = preHP - self.HP
	if dmgTaken > 0 then
		self.envAttackCooldown = Jm.toInt(f32(self.envAttackCooldown - f32(dmgTaken / f32(24))))
		self.spAttackCooldown = Jm.toInt(f32(self.spAttackCooldown - f32(dmgTaken / f32(12))))
	end

	if self.HP <= (curbracket - 1) * hpBracket then
		if self:isAlive() then
			--cannot be hit through multiple brackets at a time
			self.HP = max(self.HP, (curbracket - 2) * hpBracket)

			--changes forms!
			local newForm
			repeat
				newForm = ElementalForm.values()[J.Random.Int(3)]
			until newForm ~= self.form
			self:changeForm()
			self:spend(J.Actor.TICK)
		end
	end
end

function VaultBossElemental:die(cause: any)
	Mob.die(self, cause)
	J.Dungeon.level:unseal()
	J.GameScene.bossSlain()
end

function VaultBossElemental:sprite_(): any
	if self.form == nil then
		self:changeForm()
	end
	local sprite = Mob.sprite_(self)
	if self.form ~= nil then
		sprite:setForm(self.form)
	end
	return sprite
end

function VaultBossElemental:add(buff: any): boolean
	if Class.isA(buff, J.PinCushion) and self.form ~= ElementalForm.FROST then
		Buff.affect(self, VaultBossElemental.PinCushionRemover).preferGrouping = self.form == ElementalForm.FIRE
	end

	local harmful = false
	if self.form == ElementalForm.FIRE then
		harmful = Class.isA(buff, J.Frost) or Class.isA(buff, J.Chill)
	elseif self.form == ElementalForm.FROST then
		harmful = Class.isA(buff, J.Burning)
	end

	--damaged by these, but much less so than regular elementals
	if harmful then
		self:damage(J.Random.NormalIntRange(5, 10), buff)
		return false
	end

	return Mob.add(self, buff)
end

function VaultBossElemental:properties(): any
	local Property = J.Char.Property
	local props = Class.make(J.HashSet, self._properties)
	if self.form == ElementalForm.FIRE then
		props:add(Property.FIERY)
	elseif self.form == ElementalForm.FROST then
		props:add(Property.ICY)
	elseif self.form == ElementalForm.SHOCK then
		props:add(Property.ELECTRIC)
	end
	return props
end

function VaultBossElemental:resist(effect: any): number
	if self.form == ElementalForm.SHOCK and effect == J.WandOfLightning then
		return 1 --shock form doesn't resist wand of lightning as it's a wand, and wands are effective vs. shock form
	end
	return Mob.resist(self, effect)
end

function VaultBossElemental:description(): string
	local Messages = J.Messages
	local desc = Mob.description(self)
	if self.form ~= nil then
		if self.form == ElementalForm.FROST then
			return desc .. "\n\n" .. Messages.get(self, "desc_frost")
		elseif self.form == ElementalForm.SHOCK then
			return desc .. "\n\n" .. Messages.get(self, "desc_shock")
		else
			return desc .. "\n\n" .. Messages.get(self, "desc_fire")
		end
	else
		return desc
	end
end

local FORM = "elemental_form"

local ENV_ATK_COOLDOWN = "env_atk_cooldown"
local SP_ATK_COOLDOWN = "sp_atk_cooldown"
local SP_TARGET_CELL = "sp_target_cell"

local LAST_ENEMY_POS = "last_enemy_pos"
local LIGHTNING_OFS = "lightning_ofs"

function VaultBossElemental:storeInBundle(bundle: any)
	Mob.storeInBundle(self, bundle)
	bundle:put(FORM, self.form)

	bundle:put(ENV_ATK_COOLDOWN, self.envAttackCooldown)
	bundle:put(SP_ATK_COOLDOWN, self.spAttackCooldown)
	bundle:put(SP_TARGET_CELL, self.spTargetCell)

	bundle:put(LAST_ENEMY_POS, self.lastEnemyPos)
	bundle:put(LIGHTNING_OFS, self.lightningOfs)
end

function VaultBossElemental:restoreFromBundle(bundle: any)
	Mob.restoreFromBundle(self, bundle)
	self.form = bundle:getEnum(FORM, ElementalForm)

	self.envAttackCooldown = bundle:getInt(ENV_ATK_COOLDOWN)
	self.spAttackCooldown = bundle:getInt(SP_ATK_COOLDOWN)
	self.spTargetCell = bundle:getInt(SP_TARGET_CELL)

	self.lastEnemyPos = bundle:getInt(LAST_ENEMY_POS)
	self.lightningOfs = bundle:getInt(LIGHTNING_OFS)

	J.BossHealthBar.assignBoss(self)
end

-- emitters.on = false for each, then clear (the buffs' shared fx teardown)
local function stopEmitters(emitters: any)
	for _, e in emitters do
		e.on = false
	end
	emitters:clear()
end

-- ---------- VaultBossElemental.PinCushionRemover (public static, a Buff) ----------

--used to forcefully remove pincushion after its applied
local PinCushionRemover = Class.new(PREFIX .. "PinCushionRemover", Buff)
VaultBossElemental.PinCushionRemover = PinCushionRemover

function PinCushionRemover:init()
	Buff.init(self)
	self._actPriority = J.Actor.VFX_PRIO

	--triggered when elemental is currently in or leaving fire form, making collecting easier
	self.preferGrouping = false
end

function PinCushionRemover:act(): boolean
	local Dungeon, PathFinder, PinCushion = J.Dungeon, J.PathFinder, J.PinCushion
	local target = self.target

	if target:buff(PinCushion) == nil then
		self:detach()
		return true
	end

	PathFinder.buildDistanceMap(target.pos, Dungeon.level.passable, 2)
	local candidates = Class.make(J.ArrayList)
	local furthestDist = 1
	local closestDist = 100
	for i = 0, Dungeon.level:length() - 1 do
		if PathFinder.distance[i] == 2 then
			local dist = Dungeon.level:distance(i, Dungeon.hero.pos)
			if dist > 1 then
				if dist < closestDist then
					closestDist = dist
				end
				if dist > furthestDist then
					furthestDist = dist
				end
				candidates:add(i)
			end
		end
	end

	--prevent overlap if hero is close
	if abs(furthestDist - closestDist) <= 1 then
		furthestDist += 1
		closestDist -= 1
	end

	local existingStacks = Class.make(J.ArrayList)

	for _, i in candidates:toArray() do
		local dist = Dungeon.level:distance(i, Dungeon.hero.pos)
		if dist <= closestDist or dist >= furthestDist then
			candidates:remove(i)
		else
			if Dungeon.level.heaps:get(i) ~= nil then
				existingStacks:add(i)
			end
		end
	end

	--always place thrown weapons onto each other if possible, but only in fire form
	if self.preferGrouping and not existingStacks:isEmpty() then
		candidates = existingStacks
	end

	while target:buff(PinCushion) ~= nil do
		local item = target:buff(PinCushion):grabOne()

		Dungeon.level:drop(item, J.Random.element(candidates)).sprite:drop(target.pos)
	end
	self:detach()
	return true
end

--[[**************************
 *** Fire Form Abilities ***
 *************************]]

function VaultBossElemental:setupFireBall(enemy: any)
	local Dungeon, PathFinder, Random = J.Dungeon, J.PathFinder, J.Random
	--aim at direction enemy is moving
	if Dungeon.level:adjacent(enemy.pos, self.lastEnemyPos) then
		self.spTargetCell = enemy.pos + (enemy.pos - self.lastEnemyPos)
	else
		--random otherwise
		self.spTargetCell = enemy.pos + PathFinder.NEIGHBOURS8[Random.Int(8)]
	end

	--if there's a firewall, fiddle with fireball position so that it cannot be inside a firewall cell
	local wall = self:buff(VaultBossElemental.FireWall)
	if wall ~= nil then
		local ofs = 0
		local valid
		repeat
			valid = true
			for _, i in wall.cells do
				if i == self.spTargetCell + ofs then
					repeat
						ofs = PathFinder.NEIGHBOURS8[Random.Int(4)]
					until J.Actor.findChar(ofs) == nil
					valid = false
					break
				end
			end
		until valid
		self.spTargetCell += ofs
	end

	for _, i in PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[self.spTargetCell + i] then
			J.GameScene.targetedCell(self.spTargetCell + i, self:cooldown())
		end
	end
end

function VaultBossElemental:doFireBall(cell: number)
	local Dungeon, PathFinder, Actor = J.Dungeon, J.PathFinder, J.Actor
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	for _, i in PathFinder.NEIGHBOURS9 do
		if Dungeon.level.solid[cell + i] then
			continue
		end

		J.CellEmitter.get(cell + i):burst(J.FlameParticle.FACTORY, 10)
		J.GameScene.add(J.Blob.seed(cell + i, 2, J.get("spd/actors/blobs/Fire")))

		local ch = Actor.findChar(cell + i)
		if ch ~= nil and not Class.isA(ch, VaultBossElemental) then
			--at this depth fire deals ~32 damage, already loads
			Buff.affect(ch, J.Burning):reignite(ch)
			if ch == Dungeon.hero then
				J.Statistics.questScores[3] -= 100
			end
		end
	end
end

function VaultBossElemental:setupFireWall()
	local Dungeon, Random = J.Dungeon, J.Random
	local wall = Buff.append(self, VaultBossElemental.FireWall)
	wall.cells = JArray.new(10, 0)
	local r = Dungeon.level:room(self.pos)
	local c = r:center()
	local i = 0

	local wallDistances = Class.make(J.ArrayList)

	--0,1,2,3 for left,top,right,bottom
	local heroPos = Dungeon.level:cellToPoint(Dungeon.hero.pos)
	wallDistances:add(0, heroPos.x - (c.x - 6))
	wallDistances:add(1, heroPos.y - (c.y - 6))
	wallDistances:add(2, (c.x + 6) - heroPos.x)
	wallDistances:add(3, (c.y + 6) - heroPos.y)

	local sortedDistances = wallDistances:clone()
	J.Collections.shuffle(sortedDistances)
	J.Collections.sort(sortedDistances)

	local wallFrom = 0
	local minSkipDist, maxSkipDist

	--always pick the furthest wall when above half HP
	if self.HP > Jm.idiv(self.HT, 2) then
		minSkipDist = 1
		maxSkipDist = 3
		repeat
			wallFrom = Random.Int(4)
		until not (wallDistances:get(wallFrom) < sortedDistances:get(1))
	--otherwise always pick between 2nd and 3rd furthest
	else
		minSkipDist = 4
		maxSkipDist = 6
		--in the specific cases of 2x2 walls being equidistant (or all 4 walls equidistant) just pick a random wall
		if sortedDistances:get(0) == sortedDistances:get(1) and sortedDistances:get(2) == sortedDistances:get(3) then
			wallFrom = Random.Int(4)
		else
			repeat
				wallFrom = Random.Int(4)
			until not (
					wallDistances:get(wallFrom) == sortedDistances:get(0)
					or wallDistances:get(wallFrom) == sortedDistances:get(3)
				)
		end
	end

	local width = Dungeon.level:width()
	if wallFrom == 1 or wallFrom == 3 then
		local y
		if wallFrom == 1 then
			y = c.y - 6
			wall.direction = width
		else
			y = c.y + 6
			wall.direction = -width
		end
		local skip
		repeat
			skip = Random.IntRange(c.x - 5, c.x + 5)
		until not (abs(skip - heroPos.x) > maxSkipDist or abs(skip - heroPos.x) < minSkipDist)
		for x = c.x - 5, c.x + 5 do
			if x == skip then
				continue
			end
			wall.cells[i] = x + (y * width)
			i += 1
		end
	else
		local x
		if wallFrom == 0 then
			x = c.x - 6
			wall.direction = 1
		else
			x = c.x + 6
			wall.direction = -1
		end
		local skip
		repeat
			skip = Random.IntRange(c.y - 5, c.y + 5)
		until not (abs(skip - heroPos.y) > maxSkipDist or abs(skip - heroPos.y) < minSkipDist)
		for y = c.y - 5, c.y + 5 do
			if y == skip then
				continue
			end
			wall.cells[i] = x + (y * width)
			i += 1
		end
	end
end

-- ---------- VaultBossElemental.FireWall (public static, a Buff) ----------

local FireWall = Class.new(PREFIX .. "FireWall", Buff)
VaultBossElemental.FireWall = FireWall

function FireWall:init()
	Buff.init(self)
	self.cells = JArray.new(0, 0)
	self.direction = 0

	self.left = 11 --always the same amount

	self.emitters = Class.make(J.ArrayList)
end

function FireWall:act(): boolean
	local Dungeon, Actor = J.Dungeon, J.Actor
	local Sample, Assets = J.Sample, J.Assets
	local cells, direction = self.cells, self.direction

	for i = 0, cells.length - 1 do
		for j = 0, 1 do
			local cell = cells[i] + j * direction
			if Dungeon.level:insideMap(cell) and not Dungeon.level.solid[cell] then
				J.CellEmitter.get(cell):burst(J.FlameParticle.FACTORY, 10)
				local ch = Actor.findChar(cell)
				if ch ~= nil and not Class.isA(ch, VaultBossElemental) then
					Buff.affect(ch, J.Burning):reignite(ch, 5) --~20 effective damage
					if ch == Dungeon.hero then
						Sample.INSTANCE:play(Assets.Sounds.BURNING)
						J.Statistics.questScores[3] -= 100
					end
				end
			end
		end

		cells[i] += direction
	end

	Sample.INSTANCE:play(Assets.Sounds.BURNING, f32(0.5))

	local left = self.left
	self.left -= 1
	if left <= 0 then
		self:detach()
	else
		self:updateFX()
	end

	self:spend(J.Actor.TICK)
	return true
end

-- private
function FireWall:updateFX()
	local Dungeon, CellEmitter, FlameParticle = J.Dungeon, J.CellEmitter, J.FlameParticle
	stopEmitters(self.emitters)

	local direction = self.direction
	for _, cell in self.cells do
		local oneOpen = false
		for j = 0, 1 do
			if Dungeon.level:insideMap(cell + j * direction) and not Dungeon.level.solid[cell + j * direction] then
				local pour = CellEmitter.get(cell + j * direction)
				pour:pour(FlameParticle.FACTORY, f32(0.1))

				self.emitters:add(pour)
				oneOpen = true
			end
		end

		if not oneOpen then
			--do a tiny flame further ahead to show player the entire wall pattern
			for j = 1, self.left do
				if Dungeon.level:insideMap(cell + j * direction) and not Dungeon.level.solid[cell + direction * j] then
					local pour = CellEmitter.center(cell + direction * j)
					pour:pour(FlameParticle.FACTORY, f32(0.5))
					self.emitters:add(pour)
					break
				end
			end
		end
	end
end

function FireWall:fx(on: boolean)
	if on then
		self:updateFX()
	else
		stopEmitters(self.emitters)
	end
end

local CELLS = "cells"
local DIRECTION = "direction"
local LEFT = "left"

function FireWall:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(CELLS, self.cells)
	bundle:put(DIRECTION, self.direction)
	bundle:put(LEFT, self.left)
end

function FireWall:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.cells = bundle:getIntArray(CELLS)
	self.direction = bundle:getInt(DIRECTION)
	self.left = bundle:getInt(LEFT)
end

--[[***************************
 *** Frost Form Abilities ***
 **************************]]

function VaultBossElemental:setupFrostCone(enemy: any)
	local Dungeon, Ballistica = J.Dungeon, J.Ballistica
	self.spTargetCell = enemy.pos
	local core = Class.make(Ballistica, self.pos, enemy.pos, Ballistica.WONT_STOP)

	local cone = Class.make(J.ConeAOE, core, 10, 50, Ballistica.STOP_SOLID)
	for _, cell in cone.cells do
		if Dungeon.level:trueDistance(cell, self.pos) <= 2 then
			J.GameScene.targetedCell(cell, self:cooldown())
		end
	end
end

function VaultBossElemental:doFrostCone(cell: number)
	local Ballistica = J.Ballistica
	local cone = Buff.append(self, VaultBossElemental.FrostCone)

	local core = Class.make(Ballistica, self.pos, cell, Ballistica.WONT_STOP)
	cone.cells = Class.make(J.ConeAOE, core, 10, 50, Ballistica.STOP_SOLID).cells
	cone.startPos = self.pos
end

-- ---------- VaultBossElemental.FrostResist (public static, a Buff) ----------

--tracker buff to ensure that hero gets a chance to act after freezing
local FrostResist = Class.new(PREFIX .. "FrostResist", Buff)
VaultBossElemental.FrostResist = FrostResist

function FrostResist:init()
	Buff.init(self)
	self._actPriority = J.Actor.BUFF_PRIO - 1 --after other buffs
end

function FrostResist:act(): boolean
	if self.target:buff(J.Frost) ~= nil then
		self:spend(self.target:cooldown())
		return true
	else
		self:detach()
		return true
	end
end

-- ---------- VaultBossElemental.FrostCone (public static, a Buff) ----------

local FrostCone = Class.new(PREFIX .. "FrostCone", Buff)
VaultBossElemental.FrostCone = FrostCone

function FrostCone:init()
	Buff.init(self)
	self.startPos = 0
	self.cells = Class.make(J.HashSet)
	self.distance = 2

	self.emitters = Class.make(J.HashSet)
end

function FrostCone:act(): boolean
	local Dungeon, Actor, Frost = J.Dungeon, J.Actor, J.Frost

	for _, cell in self.cells:toArray() do
		if Dungeon.level:trueDistance(cell, self.startPos) <= self.distance then
			J.CellEmitter.get(cell):burst(J.MagicMissile.WhiteParticle.FACTORY, 10)
			local ch = Actor.findChar(cell)
			if ch ~= nil and not Class.isA(ch, VaultBossElemental) and ch:buff(FrostResist) == nil then
				ch:damage(J.Random.NormalIntRange(10, 15), Class.make(Frost))
				Buff.affect(ch, Frost, 5)
				Buff.affect(ch, FrostResist)
				if ch == Dungeon.hero then
					J.Statistics.questScores[3] -= 100
					J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
					if not ch:isAlive() then
						J.Badges.validateDeathFromEnemyMagic()
						Dungeon.fail(self.target)
					end
				end
			end
			if Dungeon.level:trueDistance(cell, self.startPos) <= self.distance - 4 then
				self.cells:remove(cell)
			end
		end
	end

	self:updateFX()
	self.distance += 2

	if self.cells:isEmpty() then
		self:detach()
	else
		self:spend(J.Actor.TICK)
		for _, cell in self.cells do
			if
				Dungeon.level:trueDistance(cell, self.startPos) <= self.distance
				and Dungeon.level:trueDistance(cell, self.startPos) > self.distance - 2
			then
				J.GameScene.targetedCell(cell, self:cooldown())
			end
		end
	end

	return true
end

-- private
function FrostCone:updateFX()
	local Dungeon = J.Dungeon
	stopEmitters(self.emitters)

	for _, cell in self.cells do
		if Dungeon.level:trueDistance(cell, self.startPos) <= self.distance then
			local e = J.CellEmitter.get(cell)
			e:pour(J.SnowParticle.FACTORY, f32(0.1))
			self.emitters:add(e)
		end
	end
end

function FrostCone:fx(on: boolean)
	if on then
		self:updateFX()
	else
		stopEmitters(self.emitters)
	end
end

FrostCone.START_POS = "start_pos"
FrostCone.CELLS = "cells"
FrostCone.DISTANCE = "distance"

function FrostCone:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(FrostCone.START_POS, self.startPos)

	local bundleCells = JArray.new(self.cells:size(), 0)
	local i = 0
	for _, cell in self.cells do
		bundleCells[i] = cell
		i += 1
	end
	bundle:put(FrostCone.CELLS, bundleCells)
	bundle:put(FrostCone.DISTANCE, self.distance)
end

function FrostCone:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.startPos = bundle:getInt(FrostCone.START_POS)
	for _, cell in bundle:getIntArray(FrostCone.CELLS) do
		self.cells:add(cell)
	end
	self.distance = bundle:getInt(FrostCone.DISTANCE)
end

function VaultBossElemental:setupFrostVortex()
	local vortex = Buff.append(self, VaultBossElemental.FrostVortex)
	vortex.targetCell = J.Dungeon.hero.pos
end

-- ---------- VaultBossElemental.FrostVortex (public static, a Buff) ----------

local FrostVortex = Class.new(PREFIX .. "FrostVortex", Buff)
VaultBossElemental.FrostVortex = FrostVortex

function FrostVortex:init()
	Buff.init(self)
	self.targetCell = -1
	self.distance = -1000

	self.fullVortex = false
	self.altDirection = false

	self.emitters = Class.make(J.ArrayList)
end

-- the cells of this turn's arms (act and updateFX build the same set)
local function vortexCells(self: any): any
	local cells = Class.make(J.HashSet)
	if self.fullVortex then
		cells:addAll(self:getCells(self.targetCell, self.distance, -1, -1))
		cells:addAll(self:getCells(self.targetCell, self.distance, -1, 1))
		cells:addAll(self:getCells(self.targetCell, self.distance, 1, 1))
		cells:addAll(self:getCells(self.targetCell, self.distance, 1, -1))
	else
		if self.altDirection then
			cells:addAll(self:getCells(self.targetCell, self.distance, -1, -1))
			cells:addAll(self:getCells(self.targetCell, self.distance, 1, 1))
		else
			cells:addAll(self:getCells(self.targetCell, self.distance, -1, 1))
			cells:addAll(self:getCells(self.targetCell, self.distance, 1, -1))
		end
	end
	return cells
end

function FrostVortex:act(): boolean
	local Dungeon, Actor, Frost = J.Dungeon, J.Actor, J.Frost
	if self.distance == -1000 then
		local furthestDist = 0
		local dist = self:getFurthestValid(self.targetCell, -1, -1)
		if dist > furthestDist then
			furthestDist = dist
		end
		dist = self:getFurthestValid(self.targetCell, -1, 1)
		if dist > furthestDist then
			furthestDist = dist
		end
		dist = self:getFurthestValid(self.targetCell, 1, 1)
		if dist > furthestDist then
			furthestDist = dist
		end
		dist = self:getFurthestValid(self.targetCell, 1, -1)
		if dist > furthestDist then
			furthestDist = dist
		end
		self.distance = min(furthestDist, 5) --won't it always be 4 now?

		self.fullVortex = self.target.HP <= Jm.idiv(self.target.HT, 2)
		self.altDirection = J.Random.Int(2) == 0
	end

	local cells = vortexCells(self)

	self.distance -= 1

	self:updateFX()

	if cells:isEmpty() then
		self:detach()
		return true
	else
		for _, cell in cells do
			J.CellEmitter.get(cell):burst(J.MagicMissile.WhiteParticle.FACTORY, 10)
			local ch = Actor.findChar(cell)
			if ch ~= nil and not Class.isA(ch, VaultBossElemental) and ch:buff(FrostResist) == nil then
				Buff.affect(ch, Frost, 5)
				Buff.affect(ch, FrostResist)
				if ch == Dungeon.hero then
					J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
					J.Statistics.questScores[3] -= 100
				end
			end
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.GAS, f32(0.25))
		self:spend(J.Actor.TICK)
		return true
	end
end

-- private
function FrostVortex:updateFX()
	stopEmitters(self.emitters)

	if self.targetCell ~= -1 then
		local cells = vortexCells(self)

		for _, cell in cells do
			local pour = J.CellEmitter.get(cell)
			pour:pour(J.SnowParticle.FACTORY, f32(0.1))
			self.emitters:add(pour)
		end
	end
end

function FrostVortex:fx(on: boolean)
	if on then
		self:updateFX()
	else
		stopEmitters(self.emitters)
	end
end

-- private
function FrostVortex:getFurthestValid(start: number, dirX: number, dirY: number): number
	local Dungeon = J.Dungeon
	local dist = 0
	if Dungeon.level.solid[start] then
		return dist
	end
	repeat
		if dist % 2 == 0 then
			start += dirX
		else
			start += dirY * Dungeon.level:width()
		end
		dist += 1
	until not (Dungeon.level:insideMap(start) and not Dungeon.level.solid[start])
	return dist
end

-- private
function FrostVortex:getCells(start: number, dist: number, dirX: number, dirY: number): any
	local Dungeon = J.Dungeon
	local width = Dungeon.level:width()
	dist = abs(dist)
	if self:getFurthestValid(start, dirX, dirY) < dist then
		return Class.make(J.HashSet)
	end
	local xOfs = Jm.idiv(dirX * (dist + 1), 2)
	local yOfs = Jm.idiv(dirY * dist, 2) * width
	local initialOfsCell = start + xOfs + yOfs
	local cells = Class.make(J.HashSet)
	local cell = initialOfsCell
	repeat
		cells:add(cell)
		cell += -dirX + dirY * width
	until not (Dungeon.level:insideMap(cell) and not Dungeon.level.solid[cell])
	cell = initialOfsCell
	repeat
		cells:add(cell)
		cell += dirX - dirY * width
	until not (Dungeon.level:insideMap(cell) and not Dungeon.level.solid[cell])

	return cells
end

local TARGET_CELL = "target_cell"
local V_DISTANCE = "distance"

local FULL_VORTEX = "full_vortex"
local ALT_DIR = "alt_direction"

function FrostVortex:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(TARGET_CELL, self.targetCell)
	bundle:put(V_DISTANCE, self.distance)
	bundle:put(FULL_VORTEX, self.fullVortex)
	bundle:put(ALT_DIR, self.altDirection)
end

function FrostVortex:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.targetCell = bundle:getInt(TARGET_CELL)
	self.distance = bundle:getInt(V_DISTANCE)
	self.fullVortex = bundle:getBoolean(FULL_VORTEX)
	self.altDirection = bundle:getBoolean(ALT_DIR)
end

--[[***************************
 *** Shock Form Abilities ***
 **************************]]

function VaultBossElemental:setupLightningBolt(enemy: any)
	local Ballistica, PathFinder, GameScene = J.Ballistica, J.PathFinder, J.GameScene
	self.spTargetCell = enemy.pos
	self.lightningOfs = J.Random.Int(2)

	local bolt = Class.make(Ballistica, self.pos, self.spTargetCell, Ballistica.STOP_SOLID)
	for _, cell in bolt:subPath(0, bolt.dist) do
		GameScene.targetedCell(cell, self:cooldown())
	end

	local i = self.lightningOfs % 2
	while i < PathFinder.CIRCLE8.length do
		GameScene.targetedCell(self.spTargetCell + PathFinder.CIRCLE8[i], self:cooldown())
		i += 2
	end
end

function VaultBossElemental:doLightningBolt(cell: number)
	local Dungeon, Ballistica, PathFinder, Actor = J.Dungeon, J.Ballistica, J.PathFinder, J.Actor
	local CellEmitter, SparkParticle = J.CellEmitter, J.SparkParticle
	local affectedCells = Class.make(J.HashSet)

	local bolt = Class.make(Ballistica, self.pos, cell, Ballistica.STOP_SOLID)
	for _, c in bolt:subPath(0, bolt.dist) do
		CellEmitter.get(c):burst(SparkParticle.FACTORY, 5)
		affectedCells:add(c)
	end

	local i = self.lightningOfs % 2
	while i < PathFinder.CIRCLE8.length do
		CellEmitter.get(cell + PathFinder.CIRCLE8[i]):burst(SparkParticle.FACTORY, 5)
		affectedCells:add(cell + PathFinder.CIRCLE8[i])
		i += 2
	end

	for _, c in affectedCells do
		local ch = Actor.findChar(c)
		if ch ~= nil and not Class.isA(ch, VaultBossElemental) and ch:buff(VaultBossElemental.ShockResist) == nil then
			ch:damage(J.Random.NormalIntRange(20, 30), Class.make(J.Electricity))
			Buff.prolong(ch, J.Paralysis, 1)
			Buff.affect(ch, VaultBossElemental.ShockResist)
			ch.sprite:centerEmitter():burst(SparkParticle.FACTORY, 3)
			ch.sprite:flash()
			if ch == Dungeon.hero then
				J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
				J.PixelScene.shake(2, f32(0.3))
				J.Statistics.questScores[3] -= 100
				if not ch:isAlive() then
					J.Badges.validateDeathFromEnemyMagic()
					Dungeon.fail(self)
				end
			end
		end
	end

	local ofs = self.lightningOfs
	self.sprite.parent:add(
		Class.make(J.Lightning, cell + PathFinder.CIRCLE8[ofs], cell + PathFinder.CIRCLE8[ofs + 4], nil)
	)
	self.sprite.parent:add(
		Class.make(J.Lightning, cell + PathFinder.CIRCLE8[ofs + 2], cell + PathFinder.CIRCLE8[ofs + 6], nil)
	)
end

-- ---------- VaultBossElemental.ShockResist (public static, a Buff) ----------

--tracker buff to ensure that hero gets a chance to act after freezing
local ShockResist = Class.new(PREFIX .. "ShockResist", Buff)
VaultBossElemental.ShockResist = ShockResist

function ShockResist:init()
	Buff.init(self)
	self._actPriority = J.Actor.BUFF_PRIO - 1 --after other buffs
end

function ShockResist:act(): boolean
	if self.target:buff(J.Paralysis) ~= nil then
		self:spend(self.target:cooldown())
		return true
	else
		self:detach()
		return true
	end
end

--TODO these aren't working great atm, perhaps it's better to use more but always go straight?
function VaultBossElemental:setupLightningChase()
	local Dungeon = J.Dungeon
	local width = Dungeon.level:width()
	local r = Dungeon.level:room(self.pos)
	local c = r:center()

	local alt = J.Random.Int(2) == 0

	if alt or self.HP <= Jm.idiv(self.HT, 2) then
		local chase = Buff.append(self, VaultBossElemental.LightningChase)
		chase.curCell = c.x + (c.y - 5) * width

		chase = Buff.append(self, VaultBossElemental.LightningChase)
		chase.curCell = c.x + (c.y + 5) * width
	end

	if not alt or self.HP <= Jm.idiv(self.HT, 2) then
		local chase = Buff.append(self, VaultBossElemental.LightningChase)
		chase.curCell = c.x - 5 + c.y * width

		chase = Buff.append(self, VaultBossElemental.LightningChase)
		chase.curCell = c.x + 5 + c.y * width
	end
end

-- ---------- VaultBossElemental.LightningChase (public static, a Buff) ----------

local LightningChase = Class.new(PREFIX .. "LightningChase", Buff)
VaultBossElemental.LightningChase = LightningChase

LightningChase.lastSFXTime = -1

function LightningChase:init()
	Buff.init(self)
	self.direction = -1

	self.curCell = -1
	self.midCell = -1
	self.endCell = -1

	self.emitters = Class.make(J.ArrayList)
end

function LightningChase:act(): boolean
	local Dungeon, Actor, PointF = J.Dungeon, J.Actor, J.PointF
	local CellEmitter, SparkParticle = J.CellEmitter, J.SparkParticle
	local level = Dungeon.level

	local curPos

	if self.direction == -1 then
		curPos = Class.make(PointF, level:cellToPoint(self.curCell))
		curPos.x = f32(curPos.x + f32(0.5))
		curPos.y = f32(curPos.y + f32(0.5))

		self.direction = PointF.angle(curPos, Class.make(PointF, level:cellToPoint(Dungeon.hero.pos)))

		--just started, so do initial bolt visuals

		local curCell = level:pointToCell(curPos:floor())
		CellEmitter.get(curCell):burst(SparkParticle.FACTORY, 10)
	else
		CellEmitter.get(self.curCell):burst(SparkParticle.FACTORY, 10)
		local ch = Actor.findChar(self.curCell)
		if ch ~= nil and not Class.isA(ch, VaultBossElemental) and ch:buff(ShockResist) == nil then
			self:shockChar(ch)
		end
		if level:insideMap(self.midCell) and not level.solid[self.midCell] then
			CellEmitter.get(self.midCell):burst(SparkParticle.FACTORY, 10)
			ch = Actor.findChar(self.midCell)
			if ch ~= nil and not Class.isA(ch, VaultBossElemental) and ch:buff(ShockResist) == nil then
				self:shockChar(ch)
			end
			if level:insideMap(self.endCell) and not level.solid[self.endCell] then
				CellEmitter.get(self.endCell):burst(SparkParticle.FACTORY, 10)
				ch = Actor.findChar(self.endCell)
				if ch ~= nil and not Class.isA(ch, VaultBossElemental) and ch:buff(ShockResist) == nil then
					self:shockChar(ch)
				end
			else
				self:detach()
				return true
			end
		else
			self:detach()
			return true
		end

		curPos = Class.make(PointF, level:cellToPoint(self.endCell))
		curPos.x = f32(curPos.x + f32(0.5))
		curPos.y = f32(curPos.y + f32(0.5))

		local targetAngle = PointF.angle(curPos, Class.make(PointF, level:cellToPoint(Dungeon.hero.pos)))

		if abs(f32(self.direction - targetAngle)) > PointF.PI then
			if self.direction > targetAngle then
				targetAngle = f32(targetAngle + PointF.PI2)
			else
				targetAngle = f32(targetAngle - PointF.PI2)
			end
		end

		local maxMove = J.Random.Float(f32(PointF.PI / 8), f32(PointF.PI / 6))
		if self.direction > targetAngle then
			self.direction = f32(self.direction - min(f32(self.direction - targetAngle), maxMove))
		else
			self.direction = f32(self.direction + min(f32(targetAngle - self.direction), maxMove))
		end

		if self.direction > PointF.PI then
			self.direction = f32(self.direction - PointF.PI2)
		elseif self.direction < -PointF.PI then
			self.direction = f32(self.direction + PointF.PI2)
		end
	end

	local endPos = Class.make(PointF, curPos)
	endPos:offset(Class.make(PointF, curPos):polar(self.direction, 2))
	--always snap to the middle of the cell
	endPos.x = f32(Jm.round(f32(2 * endPos.x)) / f32(2))
	endPos.y = f32(Jm.round(f32(2 * endPos.y)) / f32(2))

	local midPos = PointF.inter(curPos, endPos, f32(0.5))

	self.endCell = level:pointToCell(endPos:floor())
	self.midCell = level:pointToCell(midPos:floor())
	self.curCell = level:pointToCell(curPos:floor())

	--prevents many instances from all making their sfx at once
	if Actor.now() > LightningChase.lastSFXTime then
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING, f32(0.5))
		LightningChase.lastSFXTime = Actor.now()
	end

	self:updateFX()

	self:spend(J.Actor.TICK)
	return true
end

-- private
function LightningChase:shockChar(ch: any)
	local Dungeon = J.Dungeon
	ch:damage(J.Random.NormalIntRange(10, 15), Class.make(J.Electricity))
	Buff.prolong(ch, J.Paralysis, 1)
	Buff.affect(ch, ShockResist)
	ch.sprite:centerEmitter():burst(J.SparkParticle.FACTORY, 3)
	ch.sprite:flash()
	if ch == Dungeon.hero then
		J.Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
		J.PixelScene.shake(2, f32(0.3))
		J.Statistics.questScores[3] -= 100
		if not ch:isAlive() then
			J.Badges.validateDeathFromEnemyMagic()
			Dungeon.fail(self.target)
		end
	end
end

-- private
function LightningChase:updateFX()
	local level = J.Dungeon.level
	local CellEmitter, SparkParticle = J.CellEmitter, J.SparkParticle
	stopEmitters(self.emitters)

	for _, cell in { self.endCell, self.midCell, self.curCell } do
		if cell ~= -1 and level:insideMap(cell) and not level.solid[cell] then
			local e = CellEmitter.get(cell)
			e:pour(SparkParticle.STATIC, f32(0.1))
			self.emitters:add(e)
		end
	end
end

function LightningChase:fx(on: boolean)
	if on then
		self:updateFX()
	else
		stopEmitters(self.emitters)
	end
end

local C_DIRECTION = "direction"
local CUR_CELL = "cur_cell"
local MID_CELL = "mid_cell"
local END_CELL = "end_cell"

function LightningChase:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(C_DIRECTION, self.direction)
	bundle:put(CUR_CELL, self.curCell)
	bundle:put(MID_CELL, self.midCell)
	bundle:put(END_CELL, self.endCell)
end

function LightningChase:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	-- the original reads the float back with getInt
	self.direction = bundle:getInt(C_DIRECTION)
	self.curCell = bundle:getInt(CUR_CELL)
	self.midCell = bundle:getInt(MID_CELL)
	self.endCell = bundle:getInt(END_CELL)
	LightningChase.lastSFXTime = -1
end

return VaultBossElemental
