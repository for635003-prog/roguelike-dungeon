-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/WandOfLivingEarth.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- RockArmor's private addArmor and armorToGuardian are called by the wand and the guardian, as the
-- original's outer class may. GameScene.add(Mob, delay) puts the guardian on the level (and adds
-- its sprite and actor when a scene is up): without GameScene, Dungeon.level.mobs.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local DamageWand = J.DamageWand
local WandOfLivingEarth =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLivingEarth", DamageWand)

local Buff = J.Buff
local RockArmor = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLivingEarth$RockArmor", Buff)
WandOfLivingEarth.RockArmor = RockArmor

local NPC = J.NPC
local EarthGuardian =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLivingEarth$EarthGuardian", NPC)
WandOfLivingEarth.EarthGuardian = EarthGuardian

local GuardianWandering = Class.inner(
	Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.items.wands.WandOfLivingEarth$EarthGuardian$Wandering",
		J.Mob.Wandering
	)
)
EarthGuardian.Wandering = GuardianWandering

local function attract(): any
	return J.MagicMissile.EarthParticle.ATTRACT
end

-- GameScene.add(mob, delay)
local function addMob(mob: any, delay: number)
	J.GameScene.add(mob, delay)
end

function WandOfLivingEarth:init()
	DamageWand.init(self)
	self._image = J.ItemSpriteSheet.WAND_LIVING_EARTH
end

function WandOfLivingEarth:minAt(_lvl: number): number
	return 4
end

function WandOfLivingEarth:maxAt(lvl: number): number
	return 6 + 2 * lvl
end

function WandOfLivingEarth:onZap(bolt: any)
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Random = J.Random
	local Sample = J.Sample
	local curUser = J.Item.curUser

	local ch = Actor.findChar(bolt.collisionPos)
	local damage = self:damageRoll()
	local armorToAdd = damage

	local guardian = nil
	for _, m in Dungeon.level.mobs do
		if Class.isA(m, EarthGuardian) then
			guardian = m
			break
		end
	end

	if Class.isA(J.Stasis.getStasisAlly(), EarthGuardian) then
		guardian = J.Stasis.getStasisAlly()
	end

	local buff = curUser:buff(RockArmor)
	--only grant armor if we are shooting at an enemy, a hiding mimic, or the guardian
	if
		(guardian == nil or ch ~= guardian)
		and (
			ch == nil
			or ch.alignment == Char.Alignment.ALLY
			or ch.alignment == Char.Alignment.NEUTRAL and not Class.isA(ch, J.Mimic)
		)
	then
		armorToAdd = 0
	else
		if buff == nil and guardian == nil then
			buff = Buff.affect(curUser, RockArmor)
		end
		if buff ~= nil then
			buff:addArmor(self:buffedLvl(), armorToAdd)
		end
	end

	--shooting at the guardian
	if guardian ~= nil and guardian == ch then
		guardian.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
		guardian:setInfo(curUser, self:buffedLvl(), armorToAdd)
		self:wandProc(guardian, self:chargesPerCast())
		Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, f32(f32(0.9) * Random.Float(f32(0.87), f32(1.15))))

	--shooting the guardian at a location
	elseif guardian == nil and buff ~= nil and buff.armor >= buff:armorToGuardian() then
		--create a new guardian
		guardian = Class.make(EarthGuardian)
		guardian:setInfo(curUser, self:buffedLvl(), buff.armor)

		if buff.powerOfManyTurns > 0 then
			local PowerBuff = J.PowerOfMany.PowerBuff
			if PowerBuff ~= nil then
				Buff.affect(guardian, PowerBuff, buff.powerOfManyTurns)
			end
		end

		--if the collision pos is occupied (likely will be), then spawn the guardian in the
		--adjacent cell which is closes to the user of the wand.
		if ch ~= nil then
			ch.sprite:centerEmitter():burst(J.MagicMissile.EarthParticle.BURST, 5 + self:buffedLvl() // 2)

			self:wandProc(ch, self:chargesPerCast())
			ch:damage(damage, self)

			local closest = -1
			local passable = Dungeon.level.passable

			for _, n in J.PathFinder.NEIGHBOURS9 do
				local c = bolt.collisionPos + n
				if
					passable[c]
					and Actor.findChar(c) == nil
					and (
						closest == -1
						or (
							Dungeon.level:trueDistance(c, curUser.pos)
							< Dungeon.level:trueDistance(closest, curUser.pos)
						)
					)
				then
					closest = c
				end
			end

			if closest == -1 then
				if armorToAdd > 0 then
					curUser.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
				end
				return --do not spawn guardian or detach buff
			else
				guardian.pos = closest
				addMob(guardian, 1)
				Dungeon.level:occupyCell(guardian)
			end

			if ch.alignment == Char.Alignment.ENEMY or ch:buff(J.Amok) ~= nil then
				guardian:aggro(ch)
			end
		else
			guardian.pos = bolt.collisionPos
			addMob(guardian, 1)
			Dungeon.level:occupyCell(guardian)
		end

		guardian.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
		buff:detach()
		Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, f32(f32(0.9) * Random.Float(f32(0.87), f32(1.15))))

	--shooting at a location/enemy with no guardian being shot
	else
		if ch ~= nil then
			ch.sprite:centerEmitter():burst(J.MagicMissile.EarthParticle.BURST, 5 + self:buffedLvl() // 2)

			self:wandProc(ch, self:chargesPerCast())
			ch:damage(damage, self)
			Sample.INSTANCE:play(J.Assets.Sounds.HIT_MAGIC, 1, f32(f32(0.8) * Random.Float(f32(0.87), f32(1.15))))

			if guardian == nil then
				if armorToAdd > 0 then
					curUser.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
				end
			else
				if guardian.sprite ~= nil then --may be in stasis
					guardian.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
				end
				guardian:setInfo(curUser, self:buffedLvl(), armorToAdd)
				if ch.alignment == Char.Alignment.ENEMY or ch:buff(J.Amok) ~= nil then
					guardian:aggro(ch)
				end
			end
		else
			Dungeon.level:pressCell(bolt.collisionPos)
		end
	end
end

function WandOfLivingEarth:upgradeStat2(level: number): string?
	return tostring(16 + 8 * level)
end

function WandOfLivingEarth:upgradeStat3(level: number): string?
	if J.Dungeon.isChallenged(J.Challenges.NO_ARMOR) then
		return tostring(level) .. "-" .. tostring(2 + level)
	else
		return tostring(level) .. "-" .. tostring(3 + (3 * level))
	end
end

function WandOfLivingEarth:fx(bolt: any, callback: () -> ())
	local curUser = J.Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(curUser.sprite.parent, MagicMissile.EARTH, curUser.sprite, bolt.collisionPos, callback)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function WandOfLivingEarth:onHit(_staff: any, attacker: any, _defender: any, damage: number)
	local Dungeon = J.Dungeon
	local guardian = nil
	for _, m in Dungeon.level.mobs do
		if Class.isA(m, EarthGuardian) then
			guardian = m
			break
		end
	end

	local armor = Jm.round(f32(f32(damage * f32(0.33)) * J.Wand.procChanceMultiplier(attacker)))

	if guardian ~= nil then
		guardian.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
		guardian:setInfo(Dungeon.hero, self:buffedLvl(), armor)
	else
		attacker.sprite:centerEmitter():burst(attract(), 8 + self:buffedLvl() // 2)
		Buff.affect(attacker, RockArmor):addArmor(self:buffedLvl(), armor)
	end
end

function WandOfLivingEarth:staffFx(particle: any)
	local Random = J.Random
	local ColorMath = J.ColorMath
	if Random.Int(10) == 0 then
		particle:color(ColorMath.random(0xFFF568, 0x80791A))
	else
		particle:color(ColorMath.random(0x805500, 0x332500))
	end
	particle.am = 1
	particle:setLifespan(2)
	particle:setSize(1, 2)
	particle:shuffleXY(f32(0.5))
	local dst = Random.Float(11)
	particle.x = f32(particle.x - dst)
	particle.y = f32(particle.y + dst)
end

-- ---------- RockArmor ----------

function RockArmor:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.wandLevel = 0
	self.armor = 0

	self.powerOfManyTurns = 0
end

function RockArmor:act(): boolean
	if self.powerOfManyTurns > 0 then
		self.powerOfManyTurns = f32(self.powerOfManyTurns - 1)
		if self.powerOfManyTurns <= 0 then
			self.powerOfManyTurns = 0
			J.BuffIndicator.refreshHero()
		end
	end
	self:spend(J.Actor.TICK)
	return true
end

function RockArmor:addArmor(wandLevel: number, toAdd: number)
	self.wandLevel = math.max(self.wandLevel, wandLevel)
	self.armor += toAdd
	self.armor = math.min(self.armor, 2 * self:armorToGuardian())
end

function RockArmor:armorToGuardian(): number
	return 8 + self.wandLevel * 4
end

function RockArmor:absorb(damage: number): number
	local block = damage - Jm.idiv(damage, 2)
	if self.armor <= block then
		self:detach()
		return damage - self.armor
	else
		self.armor -= block
		return damage - block
	end
end

function RockArmor:isEmpowered(): boolean
	return self.powerOfManyTurns > 0
end

function RockArmor:icon(): number
	return J.BuffIndicator.ARMOR
end

function RockArmor:tintIcon(icon: any)
	if self:isEmpowered() then
		icon:hardlight(f32(1.8), f32(1.8), f32(0.6))
	else
		icon:brightness(f32(0.6))
	end
end

function RockArmor:iconFadePercent(): number
	return math.max(0, f32((self:armorToGuardian() - self.armor) / f32(self:armorToGuardian())))
end

function RockArmor:iconTextDisplay(): string
	return tostring(self.armor)
end

function RockArmor:desc(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc", self.armor, self:armorToGuardian())
	if self:isEmpowered() then
		desc ..= "\n\n" .. Messages.get(self, "desc_many", Jm.toInt(self.powerOfManyTurns))
	end
	return desc
end

local WAND_LEVEL = "wand_level"
local ARMOR = "armor"

local POWER_TURNS = "power_turns"

function RockArmor:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(WAND_LEVEL, self.wandLevel)
	bundle:put(ARMOR, self.armor)
	bundle:put(POWER_TURNS, self.powerOfManyTurns)
end

function RockArmor:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.wandLevel = bundle:getInt(WAND_LEVEL)
	self.armor = bundle:getInt(ARMOR)
	self.powerOfManyTurns = bundle:getFloat(POWER_TURNS)
end

-- ---------- EarthGuardian ----------

function EarthGuardian:init()
	NPC.init(self)
	local Char = J.Char
	self.spriteClass = J.EarthGuardianSprite

	self.alignment = Char.Alignment.ALLY
	self.state = self.HUNTING
	self.intelligentAlly = true

	self._properties:add(Char.Property.INORGANIC)

	self.WANDERING = Class.make(GuardianWandering, self)

	--before other mobs
	self._actPriority = J.Actor.MOB_PRIO + 1

	self.HT = 0
	self.HP = 0

	self.wandLevel = -1

	self.immunities:add(J.AllyBuff)
end

function EarthGuardian:setInfo(hero: any, wandLevel: number, healthToAdd: number)
	if wandLevel > self.wandLevel then
		self.wandLevel = wandLevel
		self.HT = 16 + 8 * wandLevel
	end
	if self.HP ~= 0 and self.sprite ~= nil then
		self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(healthToAdd), J.FloatingText.HEALING)
	end
	self.HP = math.min(self.HT, self.HP + healthToAdd)
	--half of hero's evasion
	self._defenseSkill = (hero.lvl + 4) // 2
end

function EarthGuardian:attackSkill(_target: any): number
	--same as the hero
	return 2 * self._defenseSkill + 5
end

function EarthGuardian:attackProc(enemy: any, damage: number): number
	if Class.isA(enemy, J.Mob) then
		enemy:aggro(self)
	end
	return NPC.attackProc(self, enemy, damage)
end

function EarthGuardian:damageRoll(): number
	return J.Random.NormalIntRange(2, 4 + J.Dungeon.scalingDepth() // 2)
end

function EarthGuardian:drRoll(): number
	local dr = NPC.drRoll(self)
	local Random = J.Random
	if J.Dungeon.isChallenged(J.Challenges.NO_ARMOR) then
		return dr + Random.NormalIntRange(self.wandLevel, 2 + self.wandLevel)
	else
		return dr + Random.NormalIntRange(self.wandLevel, 3 + 3 * self.wandLevel)
	end
end

function EarthGuardian:description(): string
	local Messages = J.Messages
	local desc = Messages.get(self, "desc")

	if J.Actor.chars():contains(self) then
		if J.Dungeon.isChallenged(J.Challenges.NO_ARMOR) then
			desc ..= "\n\n" .. Messages.get(self, "wand_info", self.wandLevel, 2 + self.wandLevel)
		else
			desc ..= "\n\n" .. Messages.get(self, "wand_info", self.wandLevel, 3 + 3 * self.wandLevel)
		end
	end

	return desc
end

local DEFENSE = "defense"

function EarthGuardian:storeInBundle(bundle: any)
	NPC.storeInBundle(self, bundle)
	bundle:put(DEFENSE, self._defenseSkill)
	bundle:put(WAND_LEVEL, self.wandLevel)
end

function EarthGuardian:restoreFromBundle(bundle: any)
	NPC.restoreFromBundle(self, bundle)
	self._defenseSkill = bundle:getInt(DEFENSE)
	self.wandLevel = bundle:getInt(WAND_LEVEL)
end

function GuardianWandering:act(enemyInFOV: boolean, justAlerted: boolean): boolean
	local mob = self.mob
	if not enemyInFOV then
		local Dungeon = J.Dungeon
		Buff.affect(Dungeon.hero, RockArmor):addArmor(mob.wandLevel, mob.HP)
		local PowerBuff = J.PowerOfMany.PowerBuff
		if PowerBuff ~= nil and mob:buff(PowerBuff) ~= nil then
			Buff.affect(Dungeon.hero, RockArmor).powerOfManyTurns = f32(mob:buff(PowerBuff):cooldown() + 1)
		end
		Dungeon.hero.sprite:centerEmitter():burst(attract(), 8 + mob.wandLevel // 2)
		mob:destroy()
		mob.sprite:die()
		return true
	else
		return J.Mob.Wandering.act(self, enemyInFOV, justAlerted)
	end
end

return WandOfLivingEarth
