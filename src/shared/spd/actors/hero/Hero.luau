-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/Hero.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Fields that share their names with methods (docs/PORTING.md sections 3 and 9): `STR` is `_STR`,
-- `attackSkill` `_attackSkill`, `defenseSkill` `_defenseSkill`, `ready` `_ready`, `visibleEnemies`
-- `_visibleEnemies`, `canSelfTrample` `_canSelfTrample`. Overloads that are one function here:
-- attack(enemy) and attack(enemy, dmgMulti, dmgBonus, accMulti) and move(step) and move(step,
-- travelling), as in Char; the instance maxExp() and the static maxExp(lvl), told apart by the
-- argument (a number is the level).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Char = J.Char
local Hero = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero", Char)

-- public static interface Doom { void onDeath(); }: the causes of death that write the rankings'
-- text (Hunger, Poison, ...). They implement this.
Hero.Doom = Class.interface("com.shatteredpixel.shatteredpixeldungeon.actors.hero.Hero$Doom")

-- ---------------- the hero ----------------

Hero.MAX_LEVEL = 30

Hero.STARTING_STR = 10

local TIME_TO_REST = 1
local TIME_TO_SEARCH = 2
local HUNGER_FOR_SEARCH = 6

function Hero:init()
	Char.init(self)

	self._actPriority = J.Actor.HERO_PRIO

	self.alignment = Char.Alignment.ALLY

	self.heroClass = J.HeroClass.ROGUE
	self.subClass = J.HeroSubClass.NONE
	self.armorAbility = nil
	self.talents = Class.make(J.ArrayList)
	self.metamorphedTalents = Class.make(J.LinkedHashMap)

	self._attackSkill = 10
	self._defenseSkill = 5

	self._ready = false
	self.damageInterrupt = true
	self.curAction = nil
	self.lastAction = nil

	--reference to the enemy the hero is currently in the process of attacking
	self._attackTarget = nil

	self.resting = false

	self.belongings = nil

	self._STR = 0

	self.awareness = 0

	self.lvl = 1
	self.exp = 0

	self.HTBoost = 0

	self._visibleEnemies = nil

	--This list is maintained so that some logic checks can be skipped
	-- for enemies we know we aren't seeing normally, resulting in better performance
	self.mindVisionEnemies = Class.make(J.ArrayList)

	self._canSelfTrample = false

	self.walkingToVisibleTrapInFog = false

	--effectively cache this buff to prevent having to call buff(...) a bunch (see isAlive)
	self.berserk = nil

	--used to keep track if the wait/pickup action was used
	-- so that the hero spends a turn even if the fail to pick up an item
	self.waitOrPickup = false

	-- public Hero()
	self.HT = 20
	self.HP = self.HT
	self._STR = Hero.STARTING_STR

	self.belongings = Class.make(J.Belongings, self)

	self._visibleEnemies = Class.make(J.ArrayList)
end

function Hero:updateHT(boostHP: boolean)
	local curHT = self.HT

	self.HT = 20 + 5 * (self.lvl - 1) + self.HTBoost
	local multiplier = J.RingOfMight.HTMultiplier(self)
	self.HT = Jm.round(f32(multiplier * self.HT))

	local HTBoostBuff = J.ElixirOfMight.HTBoost
	if self:buff(HTBoostBuff) ~= nil then
		self.HT += self:buff(HTBoostBuff):boost()
	end

	if boostHP then
		self.HP += math.max(self.HT - curHT, 0)
	end
	self.HP = math.min(self.HP, self.HT)
end

function Hero:STR(): number
	local strBonus = 0

	strBonus += J.RingOfMight.strengthBonus(self)

	local buff = self:buff(J.AdrenalineSurge)
	if buff ~= nil then
		strBonus += buff:boost()
	end

	local Talent = J.Talent
	if self:hasTalent(Talent.STRONGMAN) then
		strBonus += Jm.toInt(
			math.floor(f32(self._STR * f32(f32(0.03) + f32(f32(0.05) * self:pointsInTalent(Talent.STRONGMAN)))))
		)
	end

	return self._STR + strBonus
end

local CLASS = "class"
local SUBCLASS = "subClass"
local ABILITY = "armorAbility"

local ATTACK = "attackSkill"
local DEFENSE = "defenseSkill"
local STRENGTH = "STR"
local STR_BONUS = "STR_BONUS"
local LEVEL = "lvl"
local EXPERIENCE = "exp"
local HTBOOST = "htboost"

function Hero:storeInBundle(bundle: any)
	Char.storeInBundle(self, bundle)

	bundle:put(CLASS, self.heroClass)
	bundle:put(SUBCLASS, self.subClass)
	bundle:put(ABILITY, self.armorAbility)
	J.Talent.storeTalentsInBundle(bundle, self)

	bundle:put(ATTACK, self._attackSkill)
	bundle:put(DEFENSE, self._defenseSkill)

	bundle:put(STRENGTH, self._STR)
	--store the bonus for previewing runs
	bundle:put(STR_BONUS, self:STR() - self._STR)

	bundle:put(LEVEL, self.lvl)
	bundle:put(EXPERIENCE, self.exp)

	bundle:put(HTBOOST, self.HTBoost)

	self.belongings:storeInBundle(bundle)
end

function Hero:restoreFromBundle(bundle: any)
	self.lvl = bundle:getInt(LEVEL)
	self.exp = bundle:getInt(EXPERIENCE)

	self.HTBoost = bundle:getInt(HTBOOST)

	Char.restoreFromBundle(self, bundle)

	self.heroClass = bundle:getEnum(CLASS, J.HeroClass)
	self.subClass = bundle:getEnum(SUBCLASS, J.HeroSubClass)
	self.armorAbility = bundle:get(ABILITY)
	J.Talent.restoreTalentsFromBundle(bundle, self)

	self._attackSkill = bundle:getInt(ATTACK)
	self._defenseSkill = bundle:getInt(DEFENSE)

	self._STR = bundle:getInt(STRENGTH)

	self.belongings:restoreFromBundle(bundle)
end

function Hero.preview(info: any, bundle: any)
	info.level = bundle:getInt(LEVEL)
	info.str = bundle:getInt(STRENGTH)
	info.strBonus = bundle:getInt(STR_BONUS)
	info.exp = bundle:getInt(EXPERIENCE)
	info.hp = bundle:getInt(Char.TAG_HP)
	info.ht = bundle:getInt(Char.TAG_HT)
	info.shld = bundle:getInt(Char.TAG_SHLD)
	info.heroClass = bundle:getEnum(CLASS, J.HeroClass)
	info.subClass = bundle:getEnum(SUBCLASS, J.HeroSubClass)
	J.Belongings.preview(info, bundle)
end

function Hero:hasTalent(talent: any): boolean
	return self:pointsInTalent(talent) > 0
end

function Hero:pointsInTalent(talent: any): number
	for _, tier in self.talents do
		for _, f in tier:keySet() do
			if f == talent then
				return tier:get(f)
			end
		end
	end
	return 0
end

function Hero:upgradeTalent(talent: any)
	for _, tier in self.talents do
		for _, f in tier:keySet() do
			if f == talent then
				tier:put(talent, tier:get(talent) + 1)
			end
		end
	end
	J.Talent.onTalentUpgraded(self, talent)
end

function Hero:talentPointsSpent(tier: number): number
	local total = 0
	for _, i in self.talents:get(tier - 1):values() do
		total += i
	end
	return total
end

function Hero:talentPointsAvailable(tier: number): number
	local tierLevelThresholds = J.Talent.tierLevelThresholds
	if
		self.lvl < (tierLevelThresholds[tier] - 1)
		or (tier == 3 and self.subClass == J.HeroSubClass.NONE)
		or (tier == 4 and self.armorAbility == nil)
	then
		return 0
	elseif self.lvl >= tierLevelThresholds[tier + 1] then
		return tierLevelThresholds[tier + 1]
			- tierLevelThresholds[tier]
			- self:talentPointsSpent(tier)
			+ self:bonusTalentPoints(tier)
	else
		return 1 + self.lvl - tierLevelThresholds[tier] - self:talentPointsSpent(tier) + self:bonusTalentPoints(tier)
	end
end

function Hero:bonusTalentPoints(tier: number): number
	local tierLevelThresholds = J.Talent.tierLevelThresholds
	local Tracker = J.PotionOfDivineInspiration.DivineInspirationTracker
	if
		self.lvl < (tierLevelThresholds[tier] - 1)
		or (tier == 3 and self.subClass == J.HeroSubClass.NONE)
		or (tier == 4 and self.armorAbility == nil)
	then
		return 0
	elseif self:buff(Tracker) ~= nil and self:buff(Tracker):isBoosted(tier) then
		return 2
	else
		return 0
	end
end

function Hero:className(): string
	return if self.subClass == nil or self.subClass == J.HeroSubClass.NONE
		then self.heroClass:title()
		else self.subClass:title()
end

function Hero:name(): string
	local HeroDisguise = J.HeroDisguise
	if self:buff(HeroDisguise) ~= nil then
		return self:buff(HeroDisguise):getDisguise():title()
	else
		return self:className()
	end
end

function Hero:hitSound(pitch: number)
	if not J.RingOfForce.fightingUnarmed(self) then
		self.belongings:attackingWeapon():hitSound(pitch)
	elseif J.RingOfForce.getBuffedBonus(self, J.RingOfForce.Force) > 0 then
		--pitch deepens by 2.5% (additive) per point of strength, down to 75%
		Char.hitSound(self, f32(pitch * J.GameMath.gate(f32(0.75), f32(f32(1.25) - f32(f32(0.025) * self:STR())), 1)))
	else
		Char.hitSound(self, f32(pitch * f32(1.1)))
	end
end

function Hero:blockSound(pitch: number): boolean
	if self.belongings:weapon() ~= nil and self.belongings:weapon():defenseFactor(self) >= 4 then
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_PARRY, 1, pitch)
		return true
	end
	return Char.blockSound(self, pitch)
end

function Hero:live()
	for _, b in self:buffs() do
		if not b.revivePersists then
			b:detach()
		end
	end
	J.Buff.affect(self, J.Regeneration)
	J.Buff.affect(self, J.Hunger)
end

function Hero:tier(): number
	local armor = self.belongings:armor()
	if Class.isA(armor, J.ClassArmor) then
		return 6
	elseif armor ~= nil then
		return armor.tier
	else
		return 0
	end
end

function Hero:shoot(enemy: any, wep: any): boolean
	self._attackTarget = enemy
	local wasEnemy = enemy.alignment == Char.Alignment.ENEMY
		or (Class.isA(enemy, J.Mimic) and enemy.alignment == Char.Alignment.NEUTRAL)

	--temporarily set the hero's weapon to the missile weapon being used
	--TODO improve this!
	self.belongings.thrownWeapon = wep
	local hit = self:attack(enemy)
	J.Invisibility.dispel()
	self.belongings.thrownWeapon = nil

	if hit and self.subClass == J.HeroSubClass.GLADIATOR and wasEnemy then
		local combo = J.Buff.affect(self, J.Combo)
		if combo ~= nil then
			combo:hit(enemy)
		end
	end

	if hit and self.heroClass == J.HeroClass.DUELIST and wasEnemy then
		local tracker = J.Buff.affect(self, J.Sai.ComboStrikeTracker)
		if tracker ~= nil then
			tracker:addHit(self._attackTarget)
		end
	end

	self._attackTarget = nil
	return hit
end

-- attack(enemy) and attack(enemy, dmgMulti, dmgBonus, accMulti) (docs/PORTING.md section 9)
function Hero:attack(enemy: any, dmgMulti: number?, dmgBonus: number?, accMulti: number?): boolean
	if dmgMulti == nil then
		return self:attack(enemy, 1, 0, 1)
	end
	local result = Char.attack(self, enemy, dmgMulti, dmgBonus, accMulti)
	if not Class.isA(self.belongings:attackingWeapon(), J.MissileWeapon) then
		local Talent = J.Talent
		if self:buff(Talent.PreciseAssaultTracker) ~= nil then
			self:buff(Talent.PreciseAssaultTracker):detach()
		elseif self:buff(Talent.LiquidAgilACCTracker) ~= nil and self:buff(Talent.LiquidAgilACCTracker).uses <= 0 then
			self:buff(Talent.LiquidAgilACCTracker):detach()
		end
	end
	return result
end

function Hero:attackSkill(target: any): number
	local Talent = J.Talent
	local wep = self.belongings:attackingWeapon()

	local accuracy = 1
	accuracy = f32(accuracy * J.RingOfAccuracy.accuracyMultiplier(self))

	--precise assault and liquid agility
	if not Class.isA(wep, J.MissileWeapon) then
		if
			(self:hasTalent(Talent.PRECISE_ASSAULT) or self:hasTalent(Talent.LIQUID_AGILITY))
			--does not trigger on ability attacks
			and self.belongings.abilityWeapon ~= wep
			and self:buff(J.MonkEnergy.MonkAbility.UnarmedAbilityTracker) == nil
		then
			--non-duelist benefit for precise assault, can stack with liquid agility
			if self.heroClass ~= J.HeroClass.DUELIST then
				--persistent +10%/20%/30% ACC for other heroes
				accuracy = f32(accuracy * f32(1 + f32(f32(0.1) * self:pointsInTalent(Talent.PRECISE_ASSAULT))))
			end

			-- selene: allow(empty_if)
			if Class.isA(wep, J.Flail) and self:buff(J.Flail.SpinAbilityTracker) ~= nil then
				--do nothing, this is not a regular attack so don't consume talent fx
			elseif Class.isA(wep, J.Crossbow) and self:buff(J.Crossbow.ChargedShot) ~= nil then
				--do nothing, this is not a regular attack so don't consume talent fx
			elseif self:buff(Talent.PreciseAssaultTracker) ~= nil then
				-- 2x/5x/inf. ACC for duelist if she just used a weapon ability
				local pts = self:pointsInTalent(Talent.PRECISE_ASSAULT)
				if pts == 2 then
					accuracy = f32(accuracy * 5)
				elseif pts == 3 then
					accuracy = accuracy * math.huge
				else -- default: case 1:
					accuracy = f32(accuracy * 2)
				end
			elseif self:buff(Talent.LiquidAgilACCTracker) ~= nil then
				-- 3x/inf. ACC, depending on talent level
				accuracy = if self:pointsInTalent(Talent.LIQUID_AGILITY) == 2
					then accuracy * math.huge
					else f32(accuracy * 3)
				local buff = self:buff(Talent.LiquidAgilACCTracker)
				buff.uses -= 1
			end
		end
	else
		local Momentum = J.Momentum
		if self:buff(Momentum) ~= nil and self:buff(Momentum):freerunning() then
			accuracy = f32(accuracy * f32(1 + f32(self:pointsInTalent(Talent.PROJECTILE_MOMENTUM) / 2)))
		end
	end

	if self:buff(J.Scimitar.SwordDance) ~= nil then
		accuracy = f32(accuracy * f32(1.50))
	end

	-- Math.round(float) saturates at Integer.MAX_VALUE, as an infinite accuracy does
	if not J.RingOfForce.fightingUnarmed(self) then
		return math.max(
			1,
			Jm.toInt(Jm.round(f32(f32(self._attackSkill * accuracy) * wep:accuracyFactor(self, target))))
		)
	else
		return math.max(1, Jm.toInt(Jm.round(f32(self._attackSkill * accuracy))))
	end
end

function Hero:defenseSkill(enemy: any): number
	local Talent = J.Talent
	if self:buff(J.Combo.ParryTracker) ~= nil then
		if self:canAttack(enemy) and not self:isCharmedBy(enemy) then
			local riposte = J.Buff.affect(self, J.Combo.RiposteTracker)
			if riposte ~= nil then
				riposte.enemy = enemy
			end
		end
		return Char.INFINITE_EVASION
	end

	if self:buff(J.RoundShield.GuardTracker) ~= nil then
		return Char.INFINITE_EVASION
	end

	local evasion = self._defenseSkill

	evasion = f32(evasion * J.RingOfEvasion.evasionMultiplier(self))

	if self:buff(Talent.LiquidAgilEVATracker) ~= nil then
		if self:pointsInTalent(Talent.LIQUID_AGILITY) == 1 then
			evasion = f32(evasion * 3)
		elseif self:pointsInTalent(Talent.LIQUID_AGILITY) == 2 then
			return Char.INFINITE_EVASION
		end
	end

	if self:buff(J.Quarterstaff.DefensiveStance) ~= nil then
		evasion = f32(evasion * 3)
	end

	if self.paralysed > 0 then
		evasion = f32(evasion / 2)
	end

	if self.belongings:armor() ~= nil then
		evasion = self.belongings:armor():evasionFactor(self, evasion)

		--stone specifically overrides to 0 always, guaranteed hit
		local Stone = J.Stone
		if self.belongings:armor():hasGlyph(Stone, self) and not Stone.testingEvasion() then
			return 0
		end
	end

	return math.max(1, Jm.round(evasion))
end

function Hero:defenseVerb(): string
	local Messages = J.Messages
	local parry = self:buff(J.Combo.ParryTracker)
	if parry ~= nil then
		parry.parried = true
		local Combo = J.Combo
		if
			self:buff(Combo) == nil
			or self:buff(Combo):getComboCount() < 9
			or self:pointsInTalent(J.Talent.ENHANCED_COMBO) < 2
		then
			parry:detach()
		end
		return Messages.get(J.Monk, "parried")
	end

	local GuardTracker = J.RoundShield.GuardTracker
	if self:buff(GuardTracker) ~= nil then
		self:buff(GuardTracker).hasBlocked = true
		J.BuffIndicator.refreshHero()
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_PARRY, 1, J.Random.Float(f32(0.96), f32(1.05)))
		return Messages.get(GuardTracker, "guarded")
	end

	local FocusBuff = J.MonkEnergy.MonkAbility.Focus.FocusBuff
	if self:buff(FocusBuff) ~= nil then
		self:buff(FocusBuff):detach()
		if self.sprite ~= nil and self.sprite.visible then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_PARRY, 1, J.Random.Float(f32(0.96), f32(1.05)))
		end
		return Messages.get(J.Monk, "parried")
	end

	return Char.defenseVerb(self)
end

function Hero:drRoll(): number
	local Random = J.Random
	local dr = Char.drRoll(self)

	local armor = self.belongings:armor()
	if armor ~= nil then
		local armDr = Random.NormalIntRange(armor:DRMin(), armor:DRMax())
		if self:STR() < armor:STRReq() then
			armDr -= 2 * (armor:STRReq() - self:STR())
		end
		if armDr > 0 then
			dr += armDr
		end
	end
	local weapon = self.belongings:weapon()
	if weapon ~= nil and not J.RingOfForce.fightingUnarmed(self) then
		local wepDr = Random.NormalIntRange(0, weapon:defenseFactor(self))
		if self:STR() < weapon:STRReq() then
			wepDr -= 2 * (weapon:STRReq() - self:STR())
		end
		if wepDr > 0 then
			dr += wepDr
		end
	end

	if self:buff(J.HoldFast) ~= nil then
		dr += self:buff(J.HoldFast):armorBonus()
	end

	return dr
end

function Hero:damageRoll(): number
	local Talent = J.Talent
	local wep = self.belongings:attackingWeapon()
	local dmg

	if not J.RingOfForce.fightingUnarmed(self) then
		dmg = wep:damageRoll(self)

		local forceDmg = J.RingOfForce.armedDamageBonus(self, wep)
		if Class.isA(wep, J.MeleeWeapon) and wep.augment ~= nil then
			forceDmg = wep.augment:damageFactor(forceDmg)
		end
		dmg += forceDmg
	else
		dmg = J.RingOfForce.damageRoll(self)
		if J.RingOfForce.unarmedGetsWeaponAugment(self) then
			dmg = self.belongings:attackingWeapon().augment:damageFactor(dmg)
		end
	end

	local emp = self:buff(J.PhysicalEmpower)
	if emp ~= nil then
		dmg += emp.dmgBoost
		emp.left -= 1
		if emp.left <= 0 then
			emp:detach()
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG, f32(0.75), f32(1.2))
	end

	if
		self.heroClass ~= J.HeroClass.DUELIST
		and self:hasTalent(Talent.WEAPON_RECHARGING)
		and (self:buff(J.Recharging) ~= nil or self:buff(J.ArtifactRecharge) ~= nil)
	then
		dmg = Jm.round(f32(dmg * f32(f32(1.025) + f32(f32(0.025) * self:pointsInTalent(Talent.WEAPON_RECHARGING)))))
	end

	if dmg < 0 then
		dmg = 0
	end
	return dmg
end

--damage rolls that come from the hero can have their RNG influenced by clover
function Hero.heroDamageIntRange(min: number, max: number): number
	local Random = J.Random
	if Random.Float() < J.ThirteenLeafClover.alterHeroDamageChance() then
		return J.ThirteenLeafClover.alterDamageRoll(min, max)
	else
		return Random.NormalIntRange(min, max)
	end
end

function Hero:speed(): number
	local speed = Char.speed(self)

	speed = f32(speed * J.RingOfHaste.speedMultiplier(self))

	if self.belongings:armor() ~= nil then
		speed = self.belongings:armor():speedFactor(self, speed)
	end

	local momentum = self:buff(J.Momentum)
	if momentum ~= nil then
		self.sprite:sprint(if momentum:freerunning() then f32(1.5) else 1)
		speed = f32(speed * momentum:speedMultiplier())
	else
		self.sprite:sprint(1)
	end

	local natStrength = self:buff(J.NaturesPower.naturesPowerTracker)
	if natStrength ~= nil then
		speed = f32(speed * f32(2 + f32(f32(0.25) * self:pointsInTalent(J.Talent.GROWING_POWER))))
	end

	speed = J.AscensionChallenge.modifyHeroSpeed(speed)

	return speed
end

function Hero:canSurpriseAttack(): boolean
	local w = self.belongings:attackingWeapon()
	if not Class.isA(w, J.Weapon) then
		return true
	end
	if J.RingOfForce.fightingUnarmed(self) then
		return true
	end
	if self:STR() < w:STRReq() then
		return false
	end
	if Class.isA(w, J.Flail) then
		return false
	end

	return Char.canSurpriseAttack(self)
end

function Hero:canAttack(enemy: any): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	if enemy == nil or self.pos == enemy.pos or not Actor.chars():contains(enemy) then
		return false
	end

	--can always attack adjacent enemies
	if Dungeon.level:adjacent(self.pos, enemy.pos) then
		return true
	end

	local wep = Dungeon.hero.belongings:attackingWeapon()

	if wep ~= nil then
		return wep:canReach(self, enemy.pos)
	elseif self:buff(J.AscendedForm.AscendBuff) ~= nil then
		local PathFinder = J.PathFinder
		local passable = J.BArray.not_(Dungeon.level.solid, nil)
		for _, ch in Actor.chars() do
			if ch ~= self then
				passable[ch.pos] = false
			end
		end

		PathFinder.buildDistanceMap(enemy.pos, passable, 3)

		return PathFinder.distance[self.pos] <= 3
	else
		return false
	end
end

function Hero:attackDelay(): number
	local Talent = J.Talent
	if self:buff(Talent.LethalMomentumTracker) ~= nil then
		self:buff(Talent.LethalMomentumTracker):detach()
		return 0
	end

	local delay = 1

	if not J.RingOfForce.fightingUnarmed(self) then
		return f32(delay * self.belongings:attackingWeapon():delayFactor(self))
	else
		--Normally putting furor speed on unarmed attacks would be unnecessary
		--But there's going to be that one guy who gets a furor+force ring combo
		--This is for that one guy, you shall get your fists of fury!
		local speed = J.RingOfFuror.attackSpeedMultiplier(self)

		--ditto for furor + sword dance!
		if self:buff(J.Scimitar.SwordDance) ~= nil then
			speed = f32(speed + f32(0.6))
		end

		--and augments + brawler's stance! My goodness, so many options now compared to 2014!
		if J.RingOfForce.unarmedGetsWeaponAugment(self) then
			delay = self.belongings._weapon.augment:delayFactor(delay)
		end

		return f32(delay / speed)
	end
end

function Hero:spend(time: number)
	Char.spend(self, time)
end

function Hero:spendConstant(time: number)
	Char.spendConstant(self, time)
end

function Hero:spendAndNextConstant(time: number)
	self:busy()
	self:spendConstant(time)
	self:next()
end

function Hero:spendAndNext(time: number)
	self:busy()
	self:spend(time)
	self:next()
end

function Hero:act(): boolean
	local Dungeon = J.Dungeon
	local HeroAction = J.HeroAction

	--calls to dungeon.observe will also update hero's local FOV.
	self.fieldOfView = Dungeon.level.heroFOV

	local EndureTracker = J.Endure.EndureTracker
	if self:buff(EndureTracker) ~= nil then
		self:buff(EndureTracker):endEnduring()
	end

	if not self._ready then
		--do a full observe (including fog update) if not resting.
		if not self.resting or self:buff(J.MindVision) ~= nil or self:buff(J.Awareness) ~= nil then
			Dungeon.observe()
		else
			--otherwise just directly re-calculate FOV
			Dungeon.level:updateFieldOfView(self, self.fieldOfView)
		end
	end

	self:checkVisibleMobs()
	local TalismanForesight = J.TalismanOfForesight.Foresight
	if self:buff(TalismanForesight) ~= nil then
		self:buff(TalismanForesight):checkAwareness()
	end
	J.BuffIndicator.refreshHero()
	J.BuffIndicator.refreshBoss()

	if self.paralysed > 0 then
		self.curAction = nil

		self:spendAndNext(J.Actor.TICK)
		return false
	end

	local actResult
	if self.curAction == nil then
		if self.resting then
			self:spendConstant(TIME_TO_REST)
			self:next()
		else
			self:ready()
		end

		--if we just loaded into a level and have a search buff, make sure to process them
		if J.Actor.now() == 0 then
			if self:buff(J.Foresight) ~= nil then
				self:search(false)
			elseif self:buff(TalismanForesight) ~= nil then
				self:buff(TalismanForesight):checkAwareness()
			end
		end

		actResult = false
	else
		self.resting = false

		self._ready = false

		local curAction = self.curAction
		if Class.isA(curAction, HeroAction.Move) then
			actResult = self:actMove(curAction)
		elseif Class.isA(curAction, HeroAction.Interact) then
			actResult = self:actInteract(curAction)
		elseif Class.isA(curAction, HeroAction.Buy) then
			actResult = self:actBuy(curAction)
		elseif Class.isA(curAction, HeroAction.PickUp) then
			actResult = self:actPickUp(curAction)
		elseif Class.isA(curAction, HeroAction.OpenChest) then
			actResult = self:actOpenChest(curAction)
		elseif Class.isA(curAction, HeroAction.Unlock) then
			actResult = self:actUnlock(curAction)
		elseif Class.isA(curAction, HeroAction.Mine) then
			actResult = self:actMine(curAction)
		elseif Class.isA(curAction, HeroAction.LvlTransition) then
			actResult = self:actTransition(curAction)
		elseif Class.isA(curAction, HeroAction.Attack) then
			actResult = self:actAttack(curAction)
		elseif Class.isA(curAction, HeroAction.Alchemy) then
			actResult = self:actAlchemy(curAction)
		else
			actResult = false
		end
	end

	return actResult
end

function Hero:busy()
	self._ready = false
end

-- private void ready()
function Hero:ready()
	local Dungeon = J.Dungeon
	local Messages = J.Messages
	if self.sprite:looping() then
		self.sprite:idle()
	end
	self.curAction = nil
	self.damageInterrupt = true
	self.waitOrPickup = false
	self._ready = true
	self._canSelfTrample = true

	J.AttackIndicator.updateState()

	J.GameScene.ready()
	--check statistics to see if vault warned?
	--or just used shared prefs?
	local SPDSettings = J.SPDSettings
	local Statistics = J.Statistics
	if
		Class.isA(Dungeon.level, J.VaultLevel)
		and self.HP < f32(self.HT * f32(0.334))
		and not Statistics.vaultInjureWarned
		and SPDSettings.vaultInjureWarns() < 3
	then
		SPDSettings.vaultInjureWarns(SPDSettings.vaultInjureWarns() + 1)
		Statistics.vaultInjureWarned = true
		J.Game.runOnRenderThread(function()
			local EscapeCrystal = J.EscapeCrystal
			local text = Messages.get(EscapeCrystal, "injure_warning_1")
			if not Dungeon.level.locked then
				text ..= "\n\n" .. Messages.get(EscapeCrystal, "injure_warning_2")
			end
			text ..= "\n\n" .. Messages.get(EscapeCrystal, "injure_warning_3")
			local WndOptions = J.WndOptions
			local wnd = Class.make(
				WndOptions,
				Class.make(J.ImpSprite),
				Messages.titleCase(Messages.get(J.Imp, "name")),
				text,
				--recycling this one
				Messages.get(J.WelcomeScene, "controller_okay")
			)
			wnd.onSelect = function(this: any, index: number)
				WndOptions.onSelect(this, index)
			end
			wnd.onBackPressed = function(_this: any)
				--do nothing, must close via button
			end
			J.GameScene.show(wnd)
		end)
	end
end

function Hero:interrupt()
	local HeroAction = J.HeroAction
	if
		self:isAlive()
		and self.curAction ~= nil
		and (
			(Class.isA(self.curAction, HeroAction.Move) and self.curAction.dst ~= self.pos)
			or Class.isA(self.curAction, HeroAction.LvlTransition)
		)
	then
		self.lastAction = self.curAction
	end
	self.curAction = nil
	J.GameScene.resetKeyHold()
	self.resting = false
end

function Hero:resume()
	self.curAction = self.lastAction
	self.lastAction = nil
	self.damageInterrupt = false
	self:next()
end

function Hero:canSelfTrample(): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	return self._canSelfTrample
		and not self.rooted
		and not self.flying
		--standing in high grass
		and (
			Dungeon.level.map[self.pos] == Terrain.HIGH_GRASS
			--standing in furrowed grass and not huntress
			or (self.heroClass ~= J.HeroClass.HUNTRESS and Dungeon.level.map[self.pos] == Terrain.FURROWED_GRASS)
			--standing on a plant
			or Dungeon.level.plants:get(self.pos) ~= nil
		)
end

-- private boolean actMove( HeroAction.Move action )
function Hero:actMove(action: any): boolean
	if self:getCloser(action.dst) then
		self._canSelfTrample = false
		return true

	--Hero moves in place if there is grass to trample
	elseif self.pos == action.dst and self:canSelfTrample() then
		self._canSelfTrample = false
		J.Dungeon.level:pressCell(self.pos)
		self:spendAndNext(f32(1 / self:speed()))
		return false
	else
		self:ready()
		return false
	end
end

function Hero:actInteract(action: any): boolean
	local ch = action.ch

	if ch:isAlive() and ch:canInteract(self) then
		self:ready()
		self.sprite:turnTo(self.pos, ch.pos)
		return ch:interact(self)
	else
		if (self.fieldOfView[ch.pos] or Char.hasProp(ch, Char.Property.OBJECT)) and self:getCloser(ch.pos) then
			return true
		else
			self:ready()
			return false
		end
	end
end

function Hero:actBuy(action: any): boolean
	local dst = action.dst
	if self.pos == dst then
		self:ready()

		local heap = J.Dungeon.level.heaps:get(dst)
		if heap ~= nil and heap.type == J.Heap.Type.FOR_SALE and heap:size() == 1 then
			J.Game.runOnRenderThread(function()
				J.GameScene.show(Class.make(J.WndTradeItem, heap))
			end)
		end

		return false
	elseif self:getCloser(dst) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actAlchemy(action: any): boolean
	local dst = action.dst
	if J.Dungeon.level:distance(dst, self.pos) <= 1 then
		self:ready()

		local AlchemistsToolkit = J.AlchemistsToolkit
		local kit = self:buff(J.AlchemistsToolkit.kitEnergy)
		if kit ~= nil and kit:isCursed() then
			J.GLog.w(J.Messages.get(AlchemistsToolkit, "cursed"))
			return false
		end

		J.AlchemyScene.clearToolkit()
		J.ShatteredPixelDungeon.switchScene(J.AlchemyScene)
		return false
	elseif self:getCloser(dst) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actPickUp(action: any): boolean
	local Dungeon = J.Dungeon
	local GLog = J.GLog
	local Messages = J.Messages
	local dst = action.dst
	if self.pos == dst then
		local heap = Dungeon.level.heaps:get(self.pos)
		if heap ~= nil then
			local item = heap:peek()
			if item:doPickUp(self) then
				heap:pickUp()

				--TODO this statement is getting silly, might be better to handle this as a propery of items
				local MissileWeapon = J.MissileWeapon
				-- selene: allow(empty_if)
				if
					Class.isA(item, J.Dewdrop)
					or (Class.isA(item, J.DwarfToken) and J.Imp.Quest.mirrorUsed)
					or Class.isA(item, J.TimekeepersHourglass.sandBag)
					or Class.isA(item, J.DriedRose.Petal)
					or Class.isA(item, J.Key)
					or Class.isA(item, J.Guidebook)
					or (Class.isA(item, MissileWeapon) and not MissileWeapon.UpgradedSetTracker.pickupValid(self, item))
				then
					--Do Nothing
				elseif Class.isA(item, J.DarkGold) then
					local DarkGold = J.DarkGold
					local existing = self.belongings:getItem(DarkGold)
					if existing ~= nil then
						if existing:quantity() >= 40 then
							GLog.p(Messages.get(DarkGold, "you_now_have", existing:quantity()))
						else
							GLog.i(Messages.get(DarkGold, "you_now_have", existing:quantity()))
						end
					end
				else
					local important = item.unique
						and item:isIdentified()
						and (Class.isA(item, J.Scroll) or Class.isA(item, J.Potion))
					if important then
						GLog.p(Messages.capitalize(Messages.get(self, "you_now_have", item:name())))
					else
						GLog.i(Messages.capitalize(Messages.get(self, "you_now_have", item:name())))
					end
				end

				self.curAction = nil
			else
				if self.waitOrPickup then
					self:spendAndNextConstant(TIME_TO_REST)
				end

				--allow the hero to move between levels even if they can't collect the item
				if Dungeon.level:getTransition(self.pos) ~= nil then
					self:throwItems()
				else
					heap.sprite:drop()
				end

				-- selene: allow(empty_if)
				if
					Class.isA(item, J.Dewdrop)
					or Class.isA(item, J.TimekeepersHourglass.sandBag)
					or Class.isA(item, J.DriedRose.Petal)
					or Class.isA(item, J.Key)
				then
					--Do Nothing
				else
					GLog.newLine()
					GLog.n(Messages.capitalize(Messages.get(self, "you_cant_have", item:name())))
				end

				self:ready()
			end
		else
			self:ready()
		end

		return false
	elseif self:getCloser(dst) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actOpenChest(action: any): boolean
	local Dungeon = J.Dungeon
	local Type = J.Heap.Type
	local dst = action.dst
	if Dungeon.level:adjacent(self.pos, dst) or self.pos == dst then
		self.path = nil

		local heap = Dungeon.level.heaps:get(dst)
		if heap ~= nil and (heap.type ~= Type.HEAP and heap.type ~= Type.FOR_SALE) then
			local noKey = false
			if heap.type == Type.LOCKED_CHEST then
				noKey = Dungeon.branch ~= 0 or J.Notes.keyCount(Class.make(J.GoldenKey, Dungeon.depth)) < 1
			elseif heap.type == Type.CRYSTAL_CHEST then
				noKey = Dungeon.branch ~= 0 or J.Notes.keyCount(Class.make(J.CrystalKey, Dungeon.depth)) < 1
			end

			if noKey then
				J.GLog.w(J.Messages.get(self, "locked_chest"))
				self:ready()
				return false
			end

			-- selene: allow(empty_if)
			if heap.type == Type.TOMB then
				J.Sample.INSTANCE:play(J.Assets.Sounds.TOMB)
				J.PixelScene.shake(1, f32(0.5))
			elseif heap.type == Type.SKELETON or heap.type == Type.REMAINS then
				-- break
			else
				J.Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)
			end

			self.sprite:operate(dst)
		else
			self:ready()
		end

		return false
	elseif self:getCloser(dst) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actUnlock(action: any): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local doorCell = action.dst
	if Dungeon.level:adjacent(self.pos, doorCell) then
		self.path = nil

		local hasKey = false
		local door = Dungeon.level.map[doorCell]

		-- selene: allow(if_same_then_else)
		if Dungeon.branch ~= 0 then
			--keys currently do not apply to sub-floors
			hasKey = false
		elseif door == Terrain.LOCKED_DOOR and J.Notes.keyCount(Class.make(J.IronKey, Dungeon.depth)) > 0 then
			hasKey = true
		elseif door == Terrain.HERO_LKD_DR then
			local SkeletonKey = J.SkeletonKey
			if self.belongings:getItem(SkeletonKey) ~= nil and not self.belongings:getItem(SkeletonKey).cursed then
				J.GLog.i(J.Messages.get(SkeletonKey, "locked_with_key"))
				self:ready()
				return false
			else
				hasKey = true
			end
		elseif door == Terrain.CRYSTAL_DOOR and J.Notes.keyCount(Class.make(J.CrystalKey, Dungeon.depth)) > 0 then
			hasKey = true
		elseif door == Terrain.LOCKED_EXIT and J.Notes.keyCount(Class.make(J.WornKey, Dungeon.depth)) > 0 then
			hasKey = true
		end

		if hasKey then
			self.sprite:operate(doorCell)

			J.Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)
		else
			J.GLog.w(J.Messages.get(self, "locked_door"))
			self:ready()
		end

		return false
	elseif self:getCloser(doorCell) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actMine(action: any): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	if Dungeon.level:adjacent(self.pos, action.dst) then
		self.path = nil
		if
			(
				Dungeon.level.map[action.dst] == Terrain.WALL
				or Dungeon.level.map[action.dst] == Terrain.WALL_DECO
				or Dungeon.level.map[action.dst] == Terrain.MINE_CRYSTAL
				or Dungeon.level.map[action.dst] == Terrain.MINE_BOULDER
			) and Dungeon.level:insideMap(action.dst)
		then
			self.sprite:attack(action.dst, function()
				local PathFinder = J.PathFinder
				local Level = J.Level
				local GLog = J.GLog
				local Messages = J.Messages
				local Speck = J.Speck

				local crystalAdjacent = false
				for _, i in PathFinder.NEIGHBOURS8 do
					if Dungeon.level.map[action.dst + i] == Terrain.MINE_CRYSTAL then
						crystalAdjacent = true
						break
					end
				end

				--1 hunger spent total
				if Dungeon.level.map[action.dst] == Terrain.WALL_DECO then
					local DarkGold = J.DarkGold
					local gold = Class.make(DarkGold)
					if gold:doPickUp(Dungeon.hero) then
						local existing = Dungeon.hero.belongings:getItem(DarkGold)
						if existing ~= nil and existing:quantity() % 5 == 0 then
							if existing:quantity() >= 40 then
								GLog.p(Messages.get(DarkGold, "you_now_have", existing:quantity()))
							else
								GLog.i(Messages.get(DarkGold, "you_now_have", existing:quantity()))
							end
						end
						self:spend(-J.Actor.TICK) --picking up the gold doesn't spend a turn here
					else
						Dungeon.level:drop(gold, self.pos).sprite:drop()
					end
					J.PixelScene.shake(f32(0.5), f32(0.5))
					J.CellEmitter.center(action.dst):burst(Speck.factory(Speck.STAR), 7)
					J.Sample.INSTANCE:play(J.Assets.Sounds.EVOKE)
					Level.set(action.dst, Terrain.EMPTY_DECO)

					--mining gold doesn't break crystals
					crystalAdjacent = false

				--4 hunger spent total
				elseif Dungeon.level.map[action.dst] == Terrain.WALL then
					self:buff(J.Hunger):affectHunger(-3)
					J.PixelScene.shake(f32(0.5), f32(0.5))
					J.CellEmitter.get(action.dst):burst(Speck.factory(Speck.ROCK), 2)
					J.Sample.INSTANCE:play(J.Assets.Sounds.MINE)
					Level.set(action.dst, Terrain.EMPTY_DECO)

				--1 hunger spent total
				elseif Dungeon.level.map[action.dst] == Terrain.MINE_CRYSTAL then
					J.Splash.at(action.dst, 0xFFFFFF, 5)
					J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
					Level.set(action.dst, Terrain.EMPTY)

				--1 hunger spent total
				elseif Dungeon.level.map[action.dst] == Terrain.MINE_BOULDER then
					J.Splash.at(action.dst, 0x555555, 5)
					J.Sample.INSTANCE:play(J.Assets.Sounds.MINE, f32(0.6))
					Level.set(action.dst, Terrain.EMPTY_DECO)
				end

				for _, i in PathFinder.NEIGHBOURS9 do
					Dungeon.level.discoverable[action.dst + i] = true
				end
				for _, i in PathFinder.NEIGHBOURS9 do
					J.GameScene.updateMap(action.dst + i)
				end

				if crystalAdjacent then
					local delayer = Class.make(J.Delayer, f32(0.2))
					delayer.onComplete = function(_this: any)
						local broke = false
						for _, i in PathFinder.NEIGHBOURS8 do
							if Dungeon.level.map[action.dst + i] == Terrain.MINE_CRYSTAL then
								J.Splash.at(action.dst + i, 0xFFFFFF, 5)
								Level.set(action.dst + i, Terrain.EMPTY)
								broke = true
							end
						end
						if broke then
							J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
						end

						for _, i in PathFinder.NEIGHBOURS9 do
							J.GameScene.updateMap(action.dst + i)
						end
						self:spendAndNext(J.Actor.TICK)
						self:ready()
					end
					self.sprite.parent:add(delayer)
				else
					self:spendAndNext(J.Actor.TICK)
					self:ready()
				end

				Dungeon.observe()
			end)
		else
			self:ready()
		end
		return false
	elseif self:getCloser(action.dst) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actTransition(action: any): boolean
	local Dungeon = J.Dungeon
	local stairs = action.dst
	local transition = Dungeon.level:getTransition(stairs)

	if self.rooted then
		J.PixelScene.shake(1, 1)
		self:ready()
		return false
	elseif not Dungeon.level.locked and transition ~= nil and transition:inside(self.pos) then
		if Dungeon.level:activateTransition(self, transition) then
			self.curAction = nil
		else
			self:ready()
		end

		return false
	elseif self:getCloser(stairs) then
		return true
	else
		self:ready()
		return false
	end
end

function Hero:actAttack(action: any): boolean
	local Talent = J.Talent
	self._attackTarget = action.target

	if self:isCharmedBy(self._attackTarget) then
		J.GLog.w(J.Messages.get(J.Charm, "cant_attack"))
		self:ready()
		return false
	end

	if self._attackTarget:isAlive() and self:canAttack(self._attackTarget) and self._attackTarget.invisible == 0 then
		if
			self.heroClass ~= J.HeroClass.DUELIST
			and self:hasTalent(Talent.AGGRESSIVE_BARRIER)
			and self:buff(Talent.AggressiveBarrierCooldown) == nil
			and f32(self.HP / self.HT) <= f32(0.5)
		then
			local shieldAmt = 1 + 2 * self:pointsInTalent(Talent.AGGRESSIVE_BARRIER)
			local barrier = J.Buff.affect(self, J.Barrier)
			if barrier ~= nil then
				barrier:setShield(shieldAmt)
			end
			self.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shieldAmt), J.FloatingText.SHIELDING)
			J.Buff.affect(self, Talent.AggressiveBarrierCooldown, 50)
		end
		--attack target cleared on onAttackComplete
		self.sprite:attack(self._attackTarget.pos)

		return false
	else
		if self.fieldOfView[self._attackTarget.pos] and self:getCloser(self._attackTarget.pos) then
			self._attackTarget = nil
			return true
		else
			self:ready()
			self._attackTarget = nil
			return false
		end
	end
end

function Hero:attackTarget(): any
	return self._attackTarget
end

function Hero:rest(fullRest: boolean)
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	self:spendAndNextConstant(TIME_TO_REST)
	if self:hasTalent(Talent.HOLD_FAST) then
		if self.heroClass ~= J.HeroClass.WARRIOR or self:buff(J.BrokenSeal.WarriorShield) ~= nil then
			J.Buff.affect(self, J.HoldFast).pos = self.pos
		end
	end
	if self:hasTalent(Talent.PATIENT_STRIKE) then
		J.Buff.affect(Dungeon.hero, Talent.PatientStrikeTracker).pos = Dungeon.hero.pos
	end
	if not fullRest then
		if self.sprite ~= nil then
			self.sprite:showStatus(J.CharSprite.DEFAULT, J.Messages.get(self, "wait"))
		end
	end
	self.resting = fullRest
end

function Hero:attackProc(enemy: any, damage: number): number
	damage = Char.attackProc(self, enemy, damage)

	local wep
	if J.RingOfForce.fightingUnarmed(self) and not J.RingOfForce.unarmedGetsWeaponEnchantment(self) then
		wep = nil
	else
		wep = self.belongings:attackingWeapon()
	end

	damage = J.Talent.onAttackProc(self, enemy, damage)

	if wep ~= nil then
		damage = wep:proc(self, enemy, damage)
	else
		local BodyFormBuff = J.BodyForm.BodyFormBuff
		if self:buff(BodyFormBuff) ~= nil and self:buff(BodyFormBuff):enchant() ~= nil then
			damage = self:buff(BodyFormBuff):enchant():proc(Class.make(J.WornShortsword), self, enemy, damage)
		end
		local HolyWeapon = J.HolyWeapon
		if enemy:isAlive() and self:buff(J.HolyWeapon.HolyWepBuff) ~= nil then
			local dmg = if self.subClass == J.HeroSubClass.PALADIN then 6 else 2
			enemy:damage(
				Jm.round(f32(dmg * J.Weapon.Enchantment.genericProcChanceMultiplier(self))),
				HolyWeapon.INSTANCE
			)
		end
		local Smite = J.Smite
		if enemy:isAlive() and self:buff(J.Smite.SmiteTracker) ~= nil then
			enemy:damage(Smite.bonusDmg(self, enemy), Smite.INSTANCE)
		end
	end

	if self.subClass == J.HeroSubClass.SNIPER then
		if Class.isA(wep, J.MissileWeapon) and not Class.isA(wep, J.SpiritBow.SpiritArrow) and enemy ~= self then
			local Actor = J.Actor
			local hero = self
			local a = Class.make(Actor)
			a._actPriority = Actor.VFX_PRIO
			a.act = function(this: any): boolean
				local Talent = J.Talent
				local SnipersMark = J.SnipersMark
				if enemy:isAlive() then
					if hero:hasTalent(Talent.SHARED_UPGRADES) then
						local levelBonus = math.min(2 * hero:pointsInTalent(Talent.SHARED_UPGRADES), wep:buffedLvl())
						-- bonus dmg is 16.67% x weapon level, max of 2/4/6
						local bonusDmg = f32(levelBonus / 6)
						J.Buff.prolong(hero, SnipersMark, SnipersMark.DURATION + levelBonus):set(enemy:id(), bonusDmg)
					else
						J.Buff.prolong(hero, SnipersMark, SnipersMark.DURATION):set(enemy:id(), 0)
					end
				end
				Actor.remove(this)
				return true
			end
			Actor.add(a)
		end
	end

	return damage
end

function Hero:defenseProc(enemy: any, damage: number): number
	if damage > 0 and self.subClass == J.HeroSubClass.BERSERKER then
		local berserk = J.Buff.affect(self, J.Berserk)
		if berserk ~= nil then
			berserk:damage(damage)
		end
	end

	if self.belongings:armor() ~= nil then
		damage = self.belongings:armor():proc(enemy, self, damage)
	else
		local BodyFormBuff = J.BodyForm.BodyFormBuff
		if self:buff(BodyFormBuff) ~= nil and self:buff(BodyFormBuff):glyph() ~= nil then
			damage = self:buff(BodyFormBuff):glyph():proc(Class.make(J.ClothArmor), enemy, self, damage)
		end
		if self:buff(J.HolyWard.HolyArmBuff) ~= nil then
			local blocking = if self.subClass == J.HeroSubClass.PALADIN then 3 else 1
			damage -= Jm.round(f32(blocking * J.Armor.Glyph.genericProcChanceMultiplier(enemy)))
		end
	end

	local rockArmor = self:buff(J.WandOfLivingEarth.RockArmor)
	if rockArmor ~= nil then
		damage = rockArmor:absorb(damage)
	end

	return Char.defenseProc(self, enemy, damage)
end

function Hero:glyphLevel(cls: any): number
	local BodyFormBuff = J.BodyForm.BodyFormBuff
	if self.belongings:armor() ~= nil and self.belongings:armor():hasGlyph(cls, self) then
		return math.max(Char.glyphLevel(self, cls), self.belongings._armor:buffedLvl())
	elseif
		self:buff(BodyFormBuff) ~= nil
		and self:buff(BodyFormBuff):glyph() ~= nil
		and Class.of(self:buff(BodyFormBuff):glyph()) == cls
	then
		return if self.belongings:armor() ~= nil then self.belongings._armor:buffedLvl() else 0
	else
		return Char.glyphLevel(self, cls)
	end
end

function Hero:damage(dmg: number, src: any)
	local Talent = J.Talent
	if self:buff(J.TimekeepersHourglass.timeStasis) ~= nil or self:buff(J.TimeStasis) ~= nil then
		return
	end

	--regular damage interrupt, triggers on any damage except specific mild DOT effects
	-- unless the player recently hit 'continue moving', in which case this is ignored
	if not (Class.isA(src, J.Hunger) or Class.isA(src, J.Viscosity.DeferedDamage)) and self.damageInterrupt then
		self:interrupt()
	end

	local Drowsy = J.Drowsy
	if self:buff(Drowsy) ~= nil then
		J.Buff.detach(self, Drowsy)
		J.GLog.w(J.Messages.get(self, "pain_resist"))
	end

	--temporarily assign to a float to avoid rounding a bunch
	local damage = dmg

	local endure = self:buff(J.Endure.EndureTracker)
	if not Class.isA(src, Char) then
		--reduce damage here if it isn't coming from a character (if it is we already reduced it)
		if endure ~= nil then
			damage = endure:adjustDamageTaken(dmg)
		end
		--the same also applies to challenge scroll damage reduction
		if self:buff(J.ScrollOfChallenge.ChallengeArena) ~= nil then
			damage = f32(damage * f32(0.67))
		end
		--and to monk meditate damage reduction
		if self:buff(J.MonkEnergy.MonkAbility.Meditate.MeditateResistance) ~= nil then
			damage = f32(damage * f32(0.2))
		end
	end

	--unused, could be removed
	local thorns = self:buff(J.CapeOfThorns.Thorns)
	if thorns ~= nil then
		damage = thorns:proc(Jm.toInt(damage), if Class.isA(src, Char) then src else nil, self)
	end

	if self:buff(Talent.WarriorFoodImmunity) ~= nil then
		if self:pointsInTalent(Talent.IRON_STOMACH) == 1 then
			damage = f32(damage / 4)
		elseif self:pointsInTalent(Talent.IRON_STOMACH) == 2 then
			damage = 0
		end
	end

	dmg = Jm.round(damage)

	--we ceil this one to avoid letting the player easily take 0 dmg from tenacity early
	dmg = Jm.toInt(math.ceil(f32(dmg * J.RingOfTenacity.effectiveDamageMultiplier(self))))

	local preHP = self.HP + self:shielding()
	if Class.isA(src, J.Hunger) then
		preHP -= self:shielding()
	end
	Char.damage(self, dmg, src)
	local postHP = self.HP + self:shielding()
	if Class.isA(src, J.Hunger) then
		postHP -= self:shielding()
	end
	local effectiveDamage = preHP - postHP

	if effectiveDamage <= 0 then
		return
	end

	local DuelParticipant = J.Challenge.DuelParticipant
	if self:buff(DuelParticipant) ~= nil then
		self:buff(DuelParticipant):addDamage(effectiveDamage)
	end

	--flash red when hit for serious damage.
	local percentDMG = f32(effectiveDamage / preHP) --percent of current HP that was taken
	local percentHP = f32(1 - f32((self.HT - postHP) / self.HT)) --percent health after damage was taken
	-- The flash intensity increases primarily based on damage taken and secondarily on missing HP.
	local flashIntensity = f32(f32(f32(0.25) * f32(percentDMG * percentDMG)) / percentHP)
	--if the intensity is very low don't flash at all
	if flashIntensity >= f32(0.05) then
		flashIntensity = math.min(f32(1 / 3), flashIntensity) --cap intensity at 1/3
		J.GameScene.flash(bit32.lshift(Jm.toInt(f32(0xFF * flashIntensity)), 16))
		if self:isAlive() then
			if flashIntensity >= f32(1 / 6) then
				J.Sample.INSTANCE:play(J.Assets.Sounds.HEALTH_CRITICAL, f32(f32(1 / 3) + f32(flashIntensity * 2)))
			else
				J.Sample.INSTANCE:play(J.Assets.Sounds.HEALTH_WARN, f32(f32(1 / 3) + f32(flashIntensity * 4)))
			end
			--hero gets interrupted on taking serious damage, regardless of any other factor
			self:interrupt()
			self.damageInterrupt = true
		end
	end
end

function Hero:checkVisibleMobs()
	local Dungeon = J.Dungeon
	local Notes = J.Notes
	local visible = Class.make(J.ArrayList)

	local newMob = false

	local target = nil
	for _, m in Dungeon.level.mobs:toArray() do
		if self.fieldOfView[m.pos] and m:landmark() ~= nil then
			Notes.add(m:landmark())
		end

		if self.fieldOfView[m.pos] and m.alignment == Char.Alignment.ENEMY then
			visible:add(m)
			if not self._visibleEnemies:contains(m) then
				newMob = true
			end

			--only do a simple check for mind visioned enemies, better performance
			local Ballistica = J.Ballistica
			if
				(not self.mindVisionEnemies:contains(m) and J.QuickSlotButton.autoAim(m) ~= -1)
				or (
					self.mindVisionEnemies:contains(m)
					and Class.make(Ballistica, self.pos, m.pos, Ballistica.PROJECTILE).collisionPos == m.pos
				)
			then
				-- selene: allow(if_same_then_else)
				if target == nil then
					target = m
				elseif self:distance(target) > self:distance(m) then
					target = m
				end
				local Document = J.Document
				if
					Class.isA(m, J.Snake)
					and Dungeon.level:distance(m.pos, self.pos) <= 4
					and not Document.ADVENTURERS_GUIDE:isPageRead(Document.GUIDE_EXAMINING)
				then
					J.GameScene.flashForDocument(Document.ADVENTURERS_GUIDE, Document.GUIDE_EXAMINING)
					--we set to read here to prevent this message popping up a bunch
					Document.ADVENTURERS_GUIDE:readPage(Document.GUIDE_EXAMINING)
				end
			end
		end
	end

	-- QuickSlotButton.lastTarget and target(): the interface's
	local QuickSlotButton = J.QuickSlotButton
	local lastTarget = QuickSlotButton.lastTarget
	if
		target ~= nil
		and (
			lastTarget == nil
			or not lastTarget:isAlive()
			or not lastTarget:isActive()
			or lastTarget.alignment == Char.Alignment.ALLY
			or not self.fieldOfView[lastTarget.pos]
		)
	then
		QuickSlotButton.target(target)
	end

	if newMob then
		if self.resting then
			Dungeon.observe()
		end
		self:interrupt()
	end

	self._visibleEnemies = visible

	--we also scan for blob landmarks here
	for _, b in Dungeon.level.blobs:values() do
		if b.volume > 0 and b:landmark() ~= nil and not Notes.contains(b:landmark()) then
			local cell
			local found = false
			--if a single cell within the blob is visible, we add the landmark
			for i = b.area.top, b.area.bottom - 1 do
				for j = b.area.left, b.area.right - 1 do
					cell = j + i * Dungeon.level:width()
					if self.fieldOfView[cell] and b.cur[cell] > 0 then
						Notes.add(b:landmark())
						found = true
						break
					end
				end
				if found then
					break
				end
			end

			--Clear blobs that only exist for landmarks.
			-- Might want to make this a properly if it's used more
			if found and Class.isA(b, J.WeakFloorRoom.WellID) then
				b:fullyClear()
			end
		end
	end
end

-- visibleEnemies(): the count; the field is `_visibleEnemies`
function Hero:visibleEnemies(): number
	return self._visibleEnemies:size()
end

function Hero:visibleEnemy(index: number): any
	return self._visibleEnemies:get(math.fmod(index, self._visibleEnemies:size()))
end

function Hero:getVisibleEnemies(): any
	return Class.make(J.ArrayList, self._visibleEnemies)
end

-- private boolean getCloser( final int target )
function Hero:getCloser(target: number): boolean
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local level = Dungeon.level

	if target == self.pos then
		return false
	end

	if self.rooted then
		J.PixelScene.shake(1, 1)
		return false
	end

	local step = -1

	if level:adjacent(self.pos, target) then
		self.path = nil

		if Actor.findChar(target) == nil then
			if level.passable[target] or level.avoid[target] then
				step = target
			end
			if
				self.walkingToVisibleTrapInFog
				and level.traps:get(target) ~= nil
				and level.traps:get(target).visible
				and level.traps:get(target).active
			then
				return false
			end
		end
	else
		local newPath = false
		-- selene: allow(if_same_then_else)
		if self.path == nil or self.path:isEmpty() or not level:adjacent(self.pos, self.path:getFirst()) then
			newPath = true
		elseif self.path:getLast() ~= target then
			newPath = true
		else
			if not level.passable[self.path:get(0)] or Actor.findChar(self.path:get(0)) ~= nil then
				newPath = true
			end
		end

		if newPath then
			local len = level:length()
			local p = level.passable
			local v = level.visited
			local m = level.mapped
			local passable = J.JArray.new(len, false)
			for i = 0, len - 1 do
				passable[i] = p[i] and (v[i] or m[i])
			end

			local newpath = Dungeon.findPath(self, target, passable, self.fieldOfView, true)
			if newpath ~= nil and self.path ~= nil and newpath:size() > 2 * self.path:size() then
				self.path = nil
			else
				self.path = newpath
			end
		end

		if self.path == nil then
			return false
		end
		step = self.path:removeFirst()
	end

	if step ~= -1 then
		local delay = 1

		local GreaterHaste = J.GreaterHaste
		if self:buff(GreaterHaste) ~= nil then
			delay = 0
		end

		local Levitation = J.Levitation
		local Chasm = J.Chasm
		if
			level.pit[step]
			and not level.solid[step]
			and (
				not self.flying
				or self:buff(Levitation) ~= nil
					and self:buff(Levitation):detachesWithinDelay(f32(delay / self:speed()))
			)
		then
			if not Chasm.jumpConfirmed then
				Chasm.heroJump(self)
				self:interrupt()
			else
				self.flying = false
				self:remove(self:buff(Levitation)) --directly remove to prevent cell pressing
				Chasm.heroFall(target)
			end
			self._canSelfTrample = false
			return false
		end

		if self:buff(GreaterHaste) ~= nil then
			self:buff(GreaterHaste):spendMove()
		end

		if self.subClass == J.HeroSubClass.FREERUNNER then
			J.Buff.affect(self, J.Momentum):gainStack()
		end

		local oldPos = self.pos
		self:move(step)
		self.sprite:move(oldPos, self.pos)

		self:spend(f32(delay / self:speed()))

		self:search(false)

		return true
	else
		return false
	end
end

function Hero:handle(cell: number): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local HeroAction = J.HeroAction
	local Type = J.Heap.Type
	local level = Dungeon.level

	if cell == -1 then
		return false
	end

	if self.fieldOfView == nil or self.fieldOfView.length ~= level:length() then
		self.fieldOfView = J.JArray.new(level:length(), false)
		level:updateFieldOfView(self, self.fieldOfView)
	end

	if
		not level.visited[cell]
		and not level.mapped[cell]
		and level.traps:get(cell) ~= nil
		and level.traps:get(cell).visible
		and level.traps:get(cell).active
	then
		self.walkingToVisibleTrapInFog = true
	else
		self.walkingToVisibleTrapInFog = false
	end

	local ch = J.Actor.findChar(cell)
	local heap = level.heaps:get(cell)

	if level.map[cell] == Terrain.ALCHEMY and cell ~= self.pos then
		self.curAction = Class.make(HeroAction.Alchemy, cell)
	elseif Class.isA(ch, J.Mob) and (self.fieldOfView[cell] or Char.hasProp(ch, Char.Property.OBJECT)) then
		if ch:heroShouldInteract() then
			self.curAction = Class.make(HeroAction.Interact, ch)
		else
			self.curAction = Class.make(HeroAction.Attack, ch)
		end

	--TODO perhaps only trigger this if hero is already adjacent? reducing mistaps
	elseif
		Class.isA(level, J.MiningLevel)
		and self.belongings:getItem(J.Pickaxe) ~= nil
		and (
			level.map[cell] == Terrain.WALL
			or level.map[cell] == Terrain.WALL_DECO
			or level.map[cell] == Terrain.MINE_CRYSTAL
			or level.map[cell] == Terrain.MINE_BOULDER
		)
	then
		self.curAction = Class.make(HeroAction.Mine, cell)
	elseif
		heap ~= nil
		--moving to an item doesn't auto-pickup when enemies are near...
		and (
			self._visibleEnemies:size() == 0
			or cell == self.pos
			--...but only for standard heaps. Chests and similar open as normal.
			or (heap.type ~= Type.HEAP and heap.type ~= Type.FOR_SALE)
		)
	then
		if heap.type == Type.HEAP then
			self.curAction = Class.make(HeroAction.PickUp, cell)
		elseif heap.type == Type.FOR_SALE then
			self.curAction = if heap:size() == 1 and heap:peek():value() > 0
				then Class.make(HeroAction.Buy, cell)
				else Class.make(HeroAction.PickUp, cell)
		else
			self.curAction = Class.make(HeroAction.OpenChest, cell)
		end
	elseif
		level.map[cell] == Terrain.LOCKED_DOOR
		or level.map[cell] == Terrain.HERO_LKD_DR
		or level.map[cell] == Terrain.CRYSTAL_DOOR
		or level.map[cell] == Terrain.LOCKED_EXIT
	then
		self.curAction = Class.make(HeroAction.Unlock, cell)
	elseif
		level:getTransition(cell) ~= nil
		--moving to a transition doesn't automatically trigger it when enemies are near
		and (self._visibleEnemies:size() == 0 or cell == self.pos)
		and not level.locked
		and not level.plants:containsKey(cell)
		and (Dungeon.depth < 26 or level:getTransition(cell).type == J.LevelTransition.Type.REGULAR_ENTRANCE)
	then
		self.curAction = Class.make(HeroAction.LvlTransition, cell)
	else
		self.curAction = Class.make(HeroAction.Move, cell)
		self.lastAction = nil
	end

	return true
end

function Hero:earnExp(exp: number, source: any)
	local Talent = J.Talent
	local GLog = J.GLog
	local Messages = J.Messages

	--xp granted by ascension challenge is only for on-exp gain effects
	if source ~= J.AscensionChallenge then
		self.exp += exp
	end
	local percent = f32(exp / self:maxExp())

	local chains = self:buff(J.EtherealChains.chainsRecharge)
	if chains ~= nil then
		chains:gainExp(percent)
	end

	local horn = self:buff(J.HornOfPlenty.hornRecharge)
	if horn ~= nil then
		horn:gainCharge(percent)
	end

	local kit = self:buff(J.AlchemistsToolkit.kitEnergy)
	if kit ~= nil then
		kit:gainCharge(percent)
	end

	local armband = self:buff(J.MasterThievesArmband.Thievery)
	if armband ~= nil then
		armband:gainCharge(percent)
	end

	local berserk = self:buff(J.Berserk)
	if berserk ~= nil then
		berserk:recover(percent)
	end

	if source ~= J.PotionOfExperience then
		for _, i in self.belongings do
			i:onHeroGainExp(percent, self)
		end
		local furrow = J.Talent.RejuvenatingStepsFurrow
		if self:buff(furrow) ~= nil then
			self:buff(furrow):countDown(f32(percent * 200))
			if self:buff(furrow):count() <= 0 then
				self:buff(furrow):detach()
			end
		end
		local strikeFurrow = J.ElementalStrike.ElementalStrikeFurrowCounter
		if self:buff(strikeFurrow) ~= nil then
			self:buff(strikeFurrow):countDown(f32(percent * 20))
			if self:buff(strikeFurrow):count() <= 0 then
				self:buff(strikeFurrow):detach()
			end
		end
		local hallowed = J.HallowedGround.HallowedFurrowTracker
		if self:buff(hallowed) ~= nil then
			self:buff(hallowed):countDown(f32(percent * 100))
			if self:buff(hallowed):count() <= 0 then
				self:buff(hallowed):detach()
			end
		end
	end

	local levelUp = false
	while self.exp >= self:maxExp() do
		self.exp -= self:maxExp()

		local preservation = J.Talent.WandPreservationCounter
		if self:buff(preservation) ~= nil and self:pointsInTalent(Talent.WAND_PRESERVATION) == 2 then
			self:buff(preservation):detach()
		end

		if self.lvl < Hero.MAX_LEVEL then
			self.lvl += 1
			levelUp = true

			local HTBoostBuff = J.ElixirOfMight.HTBoost
			if self:buff(HTBoostBuff) ~= nil then
				self:buff(HTBoostBuff):onLevelUp()
			end

			self:updateHT(true)
			self._attackSkill += 1
			self._defenseSkill += 1
		else
			local Bless = J.Bless
			J.Buff.prolong(self, Bless, Bless.DURATION)
			self.exp = 0

			GLog.newLine()
			GLog.p(Messages.get(self, "level_cap"))
			J.Sample.INSTANCE:play(J.Assets.Sounds.LEVELUP)
		end
	end

	if levelUp then
		if self.sprite ~= nil then
			GLog.newLine()
			GLog.p(Messages.get(self, "new_level"))
			self.sprite:showStatus(J.CharSprite.POSITIVE, Messages.get(Hero, "level_up"))
			J.Sample.INSTANCE:play(J.Assets.Sounds.LEVELUP)
			if self.lvl < Talent.tierLevelThresholds[Talent.MAX_TALENT_TIERS + 1] then
				GLog.newLine()
				GLog.p(Messages.get(self, "new_talent"))
				J.StatusPane.talentBlink = 10
				J.WndHero.lastIdx = 1
			end
		end

		J.Item.updateQuickslot()

		J.Badges.validateLevelReached()
	end
end

-- the instance maxExp() and the static maxExp(lvl): a number is the level
function Hero.maxExp(selfOrLvl: any): number
	local lvl = if type(selfOrLvl) == "number" then selfOrLvl else selfOrLvl.lvl
	return 5 + lvl * 5
end

function Hero:isStarving(): boolean
	return J.Buff.affect(self, J.Hunger):isStarving()
end

function Hero:add(buff: any): boolean
	if
		buff.type == J.Buff.buffType.NEGATIVE
		and (self:buff(J.TimekeepersHourglass.timeStasis) ~= nil or self:buff(J.TimeStasis) ~= nil)
	then
		return false
	end

	local added = Char.add(self, buff)

	if self.sprite ~= nil and added then
		local msg = buff:heroMessage()
		if msg ~= nil then
			J.GLog.w(msg)
		end

		if Class.isA(buff, J.Paralysis) or Class.isA(buff, J.Vertigo) then
			self:interrupt()
		end
	end

	J.BuffIndicator.refreshHero()

	return added
end

-- remove(Buff); remove(Class) is Char's, which removes each buff through this one
function Hero:remove(x: any): boolean?
	if x ~= nil and rawget(x, "__fullName") ~= nil then
		return Char.remove(self, x)
	end
	if Char.remove(self, x) then
		J.BuffIndicator.refreshHero()
		return true
	end
	return false
end

function Hero:onRemove()
	--same as super, except we retain charger for rankings purposes
	for _, buff in self:buffs() do
		if Class.isA(buff, J.MeleeWeapon.Charger) then
			J.Actor.remove(buff)
		else
			buff:detach()
		end
	end
end

function Hero:die(cause: any)
	local Actor = J.Actor
	self.curAction = nil

	local ankh = nil

	--look for ankhs in player inventory, prioritize ones which are blessed.
	for _, i in self.belongings:getAllItems(J.Ankh) do
		if ankh == nil or i:isBlessed() then
			ankh = i
		end
	end

	if ankh ~= nil then
		self:interrupt()

		if ankh:isBlessed() then
			self.HP = self.HT // 4

			J.PotionOfHealing.cure(self)
			local Invulnerability = J.Invulnerability
			J.Buff.prolong(self, Invulnerability, Invulnerability.DURATION)

			local SpellSprite = J.SpellSprite
			SpellSprite.show(self, SpellSprite.ANKH)
			J.GameScene.flash(0x80FFFF40)
			J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
			J.GLog.w(J.Messages.get(self, "revive"))
			J.Statistics.ankhsUsed += 1
			J.Catalog.countUse(J.Ankh)

			ankh:detach(self.belongings.backpack)

			for _, ch in Actor.chars() do
				if Class.isA(ch, J.DriedRose.GhostHero) then
					ch:sayAnhk()
					return
				end
			end
		else
			--this is hacky, basically we want to declare that a wndResurrect exists before
			--it actually gets created. This is important so that the game knows to not
			--delete the run or submit it to rankings, because a WndResurrect is about to exist
			--this is needed because the actual creation of the window is delayed here
			J.WndResurrect.instance = {}
			local finalAnkh = ankh
			J.Game.runOnRenderThread(function()
				J.GameScene.show(Class.make(J.WndResurrect, finalAnkh))
			end)

			if Class.isA(cause, Hero.Doom) then
				cause:onDeath()
			end

			local sacMark = self:buff(J.SacrificialFire.Marked)
			if sacMark ~= nil then
				sacMark:detach()
			end
		end
		return
	end

	-- Roguelike Dungeon: the death waits while a revive for Robux is offered (src/shared/Revive,
	-- docs/PORTING.md section 9); declined, it runs the three lines below
	if J.Revive.offer(self, cause) then
		return
	end

	Actor.fixTime()
	Char.die(self, cause)
	Hero.reallyDie(cause)
end

function Hero.reallyDie(cause: any)
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Random = J.Random

	local length = Dungeon.level:length()
	local map = Dungeon.level.map
	local visited = Dungeon.level.visited
	local discoverable = Dungeon.level.discoverable

	for i = 0, length - 1 do
		local terr = map[i]

		if discoverable[i] then
			visited[i] = true
			if bit32.band(Terrain.flags[terr], Terrain.SECRET) ~= 0 then
				Dungeon.level:discover(i)
			end
		end
	end

	J.Bones.leave()

	Dungeon.observe()
	J.GameScene.updateFog()

	Dungeon.hero.belongings:identify()

	local pos = Dungeon.hero.pos

	local passable = Class.make(J.ArrayList)
	for _, ofs in J.PathFinder.NEIGHBOURS8 do
		local cell = pos + ofs
		if (Dungeon.level.passable[cell] or Dungeon.level.avoid[cell]) and Dungeon.level.heaps:get(cell) == nil then
			passable:add(cell)
		end
	end
	-- java.util.Collections.shuffle(list): Collections' own generator (PORTING.md section 4)
	J.Collections.shuffle(passable)

	local items = Class.make(J.ArrayList, Dungeon.hero.belongings.backpack.items)
	for _, cell in passable do
		if items:isEmpty() then
			break
		end

		local item = Random.element(items)
		Dungeon.level:drop(item, cell).sprite:drop(pos)
		items:remove(item)
	end

	for _, c in J.Actor.chars() do
		if Class.isA(c, J.DriedRose.GhostHero) then
			c:sayHeroKilled()
		end
	end

	-- Roguelike Dungeon: a death that waited for a revive already showed these (src/shared/Revive)
	if not J.Revive.finishing then
		J.Game.runOnRenderThread(function()
			J.GameScene.gameOver()
			J.Sample.INSTANCE:play(J.Assets.Sounds.DEATH)
		end)
	end

	if Class.isA(cause, Hero.Doom) then
		cause:onDeath()
	end

	Dungeon.deleteGame(J.GamesInProgress.curSlot, true)
end

function Hero:isAlive(): boolean
	if self.HP <= 0 then
		--effectively cache this buff to prevent having to call buff(...) a bunch.
		if self.berserk == nil then
			self.berserk = self:buff(J.Berserk)
		end
		return self.berserk ~= nil and self.berserk:berserking()
	else
		self.berserk = nil
		return Char.isAlive(self)
	end
end

-- move(step) and move(step, travelling) (docs/PORTING.md section 9)
function Hero:move(step: number, travelling: boolean?)
	if travelling == nil then
		self:move(step, true)
		return
	end
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Random = J.Random
	local Sounds = J.Assets.Sounds
	local wasHighGrass = Dungeon.level.map[step] == Terrain.HIGH_GRASS

	Char.move(self, step, travelling)

	if not self.flying and travelling then
		local map = Dungeon.level.map
		if Dungeon.level.water[self.pos] then
			J.Sample.INSTANCE:play(Sounds.WATER, 1, Random.Float(f32(0.8), f32(1.25)))
		elseif map[self.pos] == Terrain.EMPTY_SP then
			J.Sample.INSTANCE:play(Sounds.STURDY, 1, Random.Float(f32(0.96), f32(1.05)))
		elseif
			map[self.pos] == Terrain.GRASS
			or map[self.pos] == Terrain.EMBERS
			or map[self.pos] == Terrain.FURROWED_GRASS
		then
			if step == self.pos and wasHighGrass then
				J.Sample.INSTANCE:play(Sounds.TRAMPLE, 1, Random.Float(f32(0.96), f32(1.05)))
			else
				J.Sample.INSTANCE:play(Sounds.GRASS, 1, Random.Float(f32(0.96), f32(1.05)))
			end
		else
			J.Sample.INSTANCE:play(Sounds.STEP, 1, Random.Float(f32(0.96), f32(1.05)))
		end
	end
end

function Hero:onAttackComplete()
	if self._attackTarget == nil then
		self.curAction = nil
		Char.onAttackComplete(self)
		return
	end

	J.AttackIndicator.target(self._attackTarget)
	local wasEnemy = self._attackTarget.alignment == Char.Alignment.ENEMY
		or (Class.isA(self._attackTarget, J.Mimic) and self._attackTarget.alignment == Char.Alignment.NEUTRAL)

	local hit = self:attack(self._attackTarget)

	J.Invisibility.dispel()
	self:spend(self:attackDelay())

	if hit and self.subClass == J.HeroSubClass.GLADIATOR and wasEnemy then
		local combo = J.Buff.affect(self, J.Combo)
		if combo ~= nil then
			combo:hit(self._attackTarget)
		end
	end

	if hit and self.heroClass == J.HeroClass.DUELIST and wasEnemy then
		local tracker = J.Buff.affect(self, J.Sai.ComboStrikeTracker)
		if tracker ~= nil then
			tracker:addHit(self._attackTarget)
		end
	end

	self.curAction = nil
	self._attackTarget = nil

	Char.onAttackComplete(self)
end

function Hero:onMotionComplete()
	J.GameScene.checkKeyHold()
end

function Hero:onOperateComplete()
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local HeroAction = J.HeroAction
	local GLog = J.GLog
	local Messages = J.Messages
	local Level = J.Level
	local Type = J.Heap.Type

	if Class.isA(self.curAction, HeroAction.Unlock) then
		local doorCell = self.curAction.dst
		local door = Dungeon.level.map[doorCell]

		local skele = self:buff(J.SkeletonKey.keyRecharge)
		local keyUseTrack = self:buff(J.SkeletonKey.KeyReplacementTracker)

		if skele ~= nil and skele:isCursed() and J.Random.Int(6) ~= 0 then
			GLog.n(Messages.get(self, "key_distracted"))
			self:spendAndNext(f32(2 * J.Key.TIME_TO_UNLOCK))
			J.Buff.affect(self, J.Hunger):affectHunger(-4)
		elseif Dungeon.level:distance(self.pos, doorCell) <= 1 then
			local hasKey = true
			if Dungeon.branch ~= 0 then
				hasKey = false --keys currently do not work in sub-floors
			elseif door == Terrain.LOCKED_DOOR then
				hasKey = J.Notes.remove(Class.make(J.IronKey, Dungeon.depth))
				if hasKey then
					if keyUseTrack ~= nil then
						keyUseTrack:processIronLockOpened()
					end
					Level.set(doorCell, Terrain.DOOR)
				end
			elseif door == Terrain.HERO_LKD_DR then
				hasKey = true
				Level.set(doorCell, Terrain.DOOR)
				GLog.i(Messages.get(J.SkeletonKey, "force_lock"))
			elseif door == Terrain.CRYSTAL_DOOR then
				hasKey = J.Notes.remove(Class.make(J.CrystalKey, Dungeon.depth))
				if hasKey then
					if keyUseTrack ~= nil then
						keyUseTrack:processCrystalLockOpened()
					end
					Level.set(doorCell, Terrain.EMPTY)
					J.Sample.INSTANCE:play(J.Assets.Sounds.TELEPORT)
					local Speck = J.Speck
					J.CellEmitter.get(doorCell):start(Speck.factory(Speck.DISCOVER), f32(0.025), 20)
				end
			else
				hasKey = J.Notes.remove(Class.make(J.WornKey, Dungeon.depth))
				if hasKey then
					Level.set(doorCell, Terrain.UNLOCKED_EXIT)
				end
			end

			if hasKey then
				J.GameScene.updateKeyDisplay()
				J.GameScene.updateMap(doorCell)
				self:spend(J.Key.TIME_TO_UNLOCK)
			end
		end
	elseif Class.isA(self.curAction, HeroAction.OpenChest) then
		local heap = Dungeon.level.heaps:get(self.curAction.dst)
		local skele = self:buff(J.SkeletonKey.keyRecharge)
		local keyUseTrack = self:buff(J.SkeletonKey.KeyReplacementTracker)

		if
			skele ~= nil
			and skele:isCursed()
			and (heap.type == Type.LOCKED_CHEST or heap.type == Type.CRYSTAL_CHEST)
			and J.Random.Int(6) ~= 0
		then
			GLog.n(Messages.get(self, "key_distracted"))
			self:spend(f32(2 * J.Key.TIME_TO_UNLOCK))
			J.Buff.affect(self, J.Hunger):affectHunger(-4)
		elseif Dungeon.level:distance(self.pos, heap.pos) <= 1 then
			local hasKey = true
			if heap.type == Type.SKELETON or heap.type == Type.REMAINS then
				J.Sample.INSTANCE:play(J.Assets.Sounds.BONES)
			elseif heap.type == Type.LOCKED_CHEST then
				--keys currently do not work in sub-floors
				hasKey = Dungeon.branch == 0 and J.Notes.remove(Class.make(J.GoldenKey, Dungeon.depth))
				if hasKey and keyUseTrack ~= nil then
					keyUseTrack:processGoldLockOpened()
				end
			elseif heap.type == Type.CRYSTAL_CHEST then
				--keys currently do not work in sub-floors
				hasKey = Dungeon.branch == 0 and J.Notes.remove(Class.make(J.CrystalKey, Dungeon.depth))
				if hasKey and keyUseTrack ~= nil then
					keyUseTrack:processCrystalLockOpened()
				end
			end

			if hasKey then
				J.GameScene.updateKeyDisplay()
				heap:open(self)
				self:spend(J.Key.TIME_TO_UNLOCK)
			end
		end
	end
	self.curAction = nil

	if not self._ready then
		Char.onOperateComplete(self)
	end
end

function Hero:search(intentional: boolean): boolean
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Talent = J.Talent
	local level = Dungeon.level

	if not self:isAlive() then
		return false
	end

	local smthFound = false

	local circular = self:pointsInTalent(Talent.WIDE_SEARCH) == 1
	local distance = if self.heroClass == J.HeroClass.ROGUE then 2 else 1
	if self:hasTalent(Talent.WIDE_SEARCH) then
		distance += 1
	end

	local Foresight = J.Foresight
	local foresight = self:buff(Foresight) ~= nil
	local foresightScan = foresight and not level.mapped[self.pos]

	if foresightScan then
		level.mapped[self.pos] = true
	end

	if foresight then
		distance = Foresight.DISTANCE
		circular = true
	end

	local c = level:cellToPoint(self.pos)

	local talisman = self:buff(J.TalismanOfForesight.Foresight)
	local cursed = talisman ~= nil and talisman:isCursed()

	local rounding = J.ShadowCaster.rounding[distance]

	local left, right
	for y = math.max(0, c.y - distance), math.min(level:height() - 1, c.y + distance) do
		if not circular then
			left = c.x - distance
		elseif rounding[math.abs(c.y - y)] < math.abs(c.y - y) then
			left = c.x - rounding[math.abs(c.y - y)]
		else
			left = distance
			while rounding[left] < rounding[math.abs(c.y - y)] do
				left -= 1
			end
			left = c.x - left
		end
		right = math.min(level:width() - 1, c.x + c.x - left)
		left = math.max(0, left)
		for curr = left + y * level:width(), right + y * level:width() do
			if (foresight or self.fieldOfView[curr]) and curr ~= self.pos then
				if foresight and (not level.mapped[curr] or foresightScan) then
					J.GameScene.checkedCell(curr, if foresightScan then self.pos else curr)
				elseif intentional then
					J.GameScene.checkedCell(curr, self.pos)
				end

				if foresight then
					level.mapped[curr] = true
				end

				if level.secret[curr] then
					local trap = level.traps:get(curr)
					local chance

					--searches aided by foresight always succeed, even if trap isn't searchable
					-- selene: allow(if_same_then_else)
					if foresight then
						chance = 1

					--otherwise if the trap isn't searchable, searching always fails
					elseif trap ~= nil and not trap.canBeSearched then
						chance = 0

					--intentional searches always succeed against regular traps and doors
					elseif intentional then
						chance = 1

					--unintentional searches always fail with a cursed talisman
					elseif cursed then
						chance = 0

					--unintentional trap detection scales from 40% at floor 0 to 30% at floor 25
					elseif level.map[curr] == Terrain.SECRET_TRAP then
						chance = f32(f32(0.4) - f32(Dungeon.depth / 250))

					--unintentional door detection scales from 20% at floor 0 to 0% at floor 20
					else
						chance = f32(f32(0.2) - f32(Dungeon.depth / 100))
					end

					--don't want to let the player search though hidden doors in tutorial
					if J.SPDSettings.intro() then
						chance = 0
					end

					if J.Random.Float() < chance then
						local oldValue = level.map[curr]

						J.GameScene.discoverTile(curr, oldValue)

						level:discover(curr)

						J.ScrollOfMagicMapping.discover(curr)

						if self.fieldOfView[curr] then
							smthFound = true
						end

						if talisman ~= nil then
							if oldValue == Terrain.SECRET_TRAP then
								talisman:charge(2)
							elseif oldValue == Terrain.SECRET_DOOR then
								talisman:charge(10)
							end
						end
					end
				end
			end
		end
	end

	if intentional then
		self.sprite:showStatus(J.CharSprite.DEFAULT, J.Messages.get(self, "search"))
		self.sprite:operate(self.pos)
		if not level.locked then
			if cursed then
				J.GLog.n(J.Messages.get(self, "search_distracted"))
				J.Buff.affect(self, J.Hunger):affectHunger(TIME_TO_SEARCH - (2 * HUNGER_FOR_SEARCH))
			else
				J.Buff.affect(self, J.Hunger):affectHunger(TIME_TO_SEARCH - HUNGER_FOR_SEARCH)
			end
		end
		self:spendAndNext(TIME_TO_SEARCH)
	end

	if smthFound then
		J.GLog.w(J.Messages.get(self, "noticed_smth"))
		J.Sample.INSTANCE:play(J.Assets.Sounds.SECRET)
		self:interrupt()
	end

	if foresight then
		J.GameScene.updateFog(self.pos, Foresight.DISTANCE + 1)
	end

	if talisman ~= nil then
		talisman:checkAwareness()
	end

	return smthFound
end

function Hero:resurrect()
	self.HP = self.HT
	self:live()

	local MagicalHolster = J.MagicalHolster
	local holster = self.belongings:getItem(MagicalHolster)

	J.Buff.affect(self, J.LostInventory)
	J.Buff.affect(self, J.Invisibility, 3)
	--lost inventory is dropped in interlevelscene

	--activate items that persist after lost inventory
	--FIXME this is very messy, maybe it would be better to just have one buff that
	-- handled all items that recharge over time?
	local Talent = J.Talent
	for _, i in self.belongings do
		-- selene: allow(if_same_then_else)
		if Class.isA(i, J.EquipableItem) and i:isEquipped(self) then
			i:activate(self)
		elseif
			Class.isA(i, J.CloakOfShadows)
			and i:keptThroughLostInventory()
			and self:hasTalent(Talent.LIGHT_CLOAK)
		then
			i:activate(self)
		elseif Class.isA(i, J.HolyTome) and i:keptThroughLostInventory() and self:hasTalent(Talent.LIGHT_READING) then
			i:activate(self)
		elseif Class.isA(i, J.Wand) and i:keptThroughLostInventory() then
			if holster ~= nil and holster:contains(i) then
				i:charge(self, MagicalHolster.HOLSTER_SCALE_FACTOR)
			else
				i:charge(self)
			end
		elseif Class.isA(i, J.MagesStaff) and i:keptThroughLostInventory() then
			i:applyWandChargeBuff(self)
		end
	end

	self:updateHT(false)
end

function Hero:next()
	if self:isAlive() then
		Char.next(self)
	end
end

return Hero
