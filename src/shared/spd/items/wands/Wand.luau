-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/wands/Wand.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Overloads are one method each (docs/PORTING.md section 9): `level()` reads and `level(n)` sets,
-- `gainCharge(amt)` is `gainCharge(amt, false)`, `charge(owner)` and `charge(owner, scale)` are one,
-- and the static `wandProc(target, wandLevel, chargesUsed)` beside the instance
-- `wandProc(target, chargesUsed)` is `Wand.wandProcStatic`. The static `zapper` listener is made on
-- first use by `Wand.getZapper()`. The field `collisionProperties` shares its name with the method
-- `collisionProperties(target)`, so the field is `_collisionProperties` (section 3).
--
-- Charger is a non-static inner class: it holds its wand as `_wand` (its method `wand()` keeps the
-- name) and is never saved.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Item = J.Item
local Wand = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand", Item)

Wand.AC_ZAP = "ZAP"

local TIME_TO_ZAP = 1

local USES_TO_ID = 10

local function shardPassiveIDDisabled(): boolean
	return J.ShardOfOblivion.passiveIDDisabled()
end

local function ringOfEnergyMultiplier(target: any): number
	return J.RingOfEnergy.rechargeSpeedMultiplier(target)
end

function Wand:init()
	Item.init(self)

	self.maxCharges = self:initialCharges()
	self.curCharges = self.maxCharges
	self.partialCharge = 0

	self.charger = nil

	self.curChargeKnown = false

	self.curseInfusionBonus = false
	self.resinBonus = 0

	self.usesLeftToID = USES_TO_ID
	self.availableUsesToID = f32(USES_TO_ID / 2)

	self._collisionProperties = J.Ballistica.MAGIC_BOLT

	self._defaultAction = Wand.AC_ZAP
	self.usesTargeting = true
	self.bones = true
end

function Wand:actions(hero: any): any
	local actions = Item.actions(self, hero)
	if self.curCharges > 0 or not self.curChargeKnown then
		actions:add(Wand.AC_ZAP)
	end

	return actions
end

function Wand:execute(hero: any, action: string?)
	if action == nil then
		Item.execute(self, hero)
		return
	end

	Item.execute(self, hero, action)

	if action == Wand.AC_ZAP then
		Item.curUser = hero
		Item.curItem = self
		J.GameScene.selectCell(Wand.getZapper())
	end
end

function Wand:targetingPos(user: any, dst: number): number
	local Ballistica = J.Ballistica
	if self.cursed and self.cursedKnown then
		return Class.make(Ballistica, user.pos, dst, Ballistica.MAGIC_BOLT).collisionPos
	else
		return Class.make(Ballistica, user.pos, dst, self._collisionProperties).collisionPos
	end
end

function Wand:onZap(_attack: any)
	error("Wand.onZap is abstract")
end

function Wand:onHit(_staff: any, _attacker: any, _defender: any, _damage: number)
	error("Wand.onHit is abstract")
end

--not affected by enchantment proc chance changers
function Wand.procChanceMultiplier(attacker: any): number
	local Talent = J.Talent
	if attacker:buff(Talent.EmpoweredStrikeTracker) ~= nil then
		return f32(1 + f32(attacker:pointsInTalent(Talent.EMPOWERED_STRIKE) / 2))
	end
	return 1
end

function Wand:tryToZap(owner: any, _target: number): boolean
	local WildMagicTracker = J.WildMagic.WildMagicTracker
	local wild = WildMagicTracker ~= nil and owner:buff(WildMagicTracker) ~= nil
	if not wild and owner:buff(J.MagicImmune) ~= nil then
		J.GLog.w(J.Messages.get(self, "no_magic"))
		return false
	end

	--if we're using wild magic, then assume we have charges
	if wild or self.curCharges >= self:chargesPerCast() then
		return true
	else
		J.GLog.w(J.Messages.get(self, "fizzles"))
		return false
	end
end

function Wand:collect(container: any?): boolean
	if container == nil then
		return self:collect(J.Dungeon.hero.belongings.backpack)
	end
	if Item.collect(self, container) then
		if container.owner ~= nil then
			local MagicalHolster = J.MagicalHolster
			if MagicalHolster ~= nil and Class.isA(container, MagicalHolster) then
				self:charge(container.owner, MagicalHolster.HOLSTER_SCALE_FACTOR)
			else
				self:charge(container.owner)
			end
		end
		return true
	else
		return false
	end
end

-- gainCharge(amt) and gainCharge(amt, overcharge)
function Wand:gainCharge(amt: number, overcharge: boolean?)
	self.partialCharge = f32(self.partialCharge + amt)
	while self.partialCharge >= 1 do
		if overcharge then
			self.curCharges = math.min(self.maxCharges + Jm.toInt(amt), self.curCharges + 1)
		else
			self.curCharges = math.min(self.maxCharges, self.curCharges + 1)
		end
		self.partialCharge = f32(self.partialCharge - 1)
		Item.updateQuickslot()
	end
end

-- charge(owner) and charge(owner, chargeScaleFactor)
function Wand:charge(owner: any, chargeScaleFactor: number?)
	if self.charger == nil then
		self.charger = Class.make(Wand.Charger, self)
	end
	self.charger:attachTo(owner)
	if chargeScaleFactor ~= nil then
		self.charger:setScaleFactor(chargeScaleFactor)
	end
end

function Wand:wandProc(target: any, chargesUsed: number)
	Wand.wandProcStatic(target, self:buffedLvl(), chargesUsed)
end

--TODO Consider externalizing char awareness buff
function Wand.wandProcStatic(target: any, wandLevel: number, chargesUsed: number)
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Buff = J.Buff
	local Random = J.Random
	local hero = Dungeon.hero
	local HeroSubClass = J.HeroSubClass
	local HeroClass = J.HeroClass

	if hero:hasTalent(Talent.ARCANE_VISION) then
		local dur = 5 + 5 * hero:pointsInTalent(Talent.ARCANE_VISION)
		local CharAwareness = J.TalismanOfForesight.CharAwareness
		if CharAwareness ~= nil then
			Buff.append(hero, CharAwareness, dur).charID = target:id()
		end
	end

	if
		target ~= hero
		and hero.subClass == HeroSubClass.WARLOCK
		--standard 1 - 0.92^x chance, plus 7%. Starts at 15%
		and Random.Float() > (f32(0.92) ^ ((wandLevel * chargesUsed) + 1) - f32(0.07))
	then
		local SoulMark = J.SoulMark
		SoulMark.prolong(target, SoulMark, SoulMark.DURATION + wandLevel)
	end

	local Illuminated = J.GuidingLight.Illuminated
	if hero.subClass == HeroSubClass.PRIEST and Illuminated ~= nil and target:buff(Illuminated) ~= nil then
		target:buff(Illuminated):detach()
		target:damage(hero.lvl + 5, J.GuidingLight.INSTANCE)
	end

	local ALLY = J.Char.Alignment.ALLY
	if
		target.alignment ~= ALLY
		and hero.heroClass ~= HeroClass.CLERIC
		and hero:hasTalent(Talent.SEARING_LIGHT)
		and hero:buff(Talent.SearingLightCooldown) == nil
	then
		if Illuminated ~= nil then
			Buff.affect(target, Illuminated)
		end
		Buff.affect(hero, Talent.SearingLightCooldown, 20)
	end

	if target.alignment ~= ALLY and hero.heroClass ~= HeroClass.CLERIC and hero:hasTalent(Talent.SUNRAY) then
		-- 15/25% chance
		if Random.Int(20) < 1 + 2 * hero:pointsInTalent(Talent.SUNRAY) then
			Buff.prolong(target, J.Blindness, 4)
		end
	end
end

function Wand:onDetach()
	self:stopCharging()
end

function Wand:stopCharging()
	if self.charger ~= nil then
		self.charger:detach()
		self.charger = nil
	end
end

-- identify() is identify(true)
function Wand:identify(byHero: boolean?): any
	self.curChargeKnown = true
	Item.identify(self, byHero)

	Item.updateQuickslot()

	return self
end

function Wand:setIDReady()
	self.usesLeftToID = -1
end

function Wand:readyToIdentify(): boolean
	return not self:isIdentified() and self.usesLeftToID <= 0
end

function Wand:onHeroGainExp(levelPercent: number, hero: any)
	levelPercent = f32(levelPercent * J.Talent.itemIDSpeedFactor(hero, self))
	if not self:isIdentified() and self.availableUsesToID <= f32(USES_TO_ID / 2) then
		--gains enough uses to ID over 1 level
		self.availableUsesToID =
			math.min(f32(USES_TO_ID / 2), f32(self.availableUsesToID + f32(f32(levelPercent * USES_TO_ID) / 2)))
	end
end

function Wand:info(): string
	local Messages = J.Messages
	local desc = Item.info(self)

	desc ..= "\n\n" .. self:statsDesc()

	if self.resinBonus == 1 then
		desc ..= "\n\n" .. Messages.get(Wand, "resin_one")
	elseif self.resinBonus > 1 then
		desc ..= "\n\n" .. Messages.get(Wand, "resin_many", self.resinBonus)
	end

	if self.cursed and self.cursedKnown then
		desc ..= "\n\n" .. Messages.get(Wand, "cursed")
	elseif not self:isIdentified() and self.cursedKnown then
		desc ..= "\n\n" .. Messages.get(Wand, "not_cursed")
	end

	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Dungeon.hero.subClass == J.HeroSubClass.BATTLEMAGE then
		desc ..= "\n\n" .. Messages.get(self, "bmage_desc")
	end

	return desc
end

function Wand:statsDesc(): string
	return J.Messages.get(self, "stats_desc")
end

function Wand:upgradeStat1(_level: number): string?
	return nil
end

function Wand:upgradeStat2(_level: number): string?
	return nil
end

function Wand:upgradeStat3(_level: number): string?
	return nil
end

function Wand:isIdentified(): boolean
	return Item.isIdentified(self) and self.curChargeKnown
end

function Wand:status(): string?
	if self.levelKnown then
		return (if self.curChargeKnown then tostring(self.curCharges) else "?") .. "/" .. tostring(self.maxCharges)
	else
		return nil
	end
end

-- level() reads; level(value) sets
function Wand:level(value: number?): any
	if value ~= nil then
		Item.level(self, value)
		self:updateLevel()
		return self
	end
	if not self.cursed and self.curseInfusionBonus then
		self.curseInfusionBonus = false
		self:updateLevel()
	end
	local level = Item.level(self)
	if self.curseInfusionBonus then
		level += 1 + Jm.idiv(level, 6)
	end
	level += self.resinBonus
	return level
end

-- upgrade(), and upgrade(n) for n upgrades
function Wand:upgrade(n: any?): any
	if type(n) == "number" then
		return Item.upgrade(self, n)
	end

	Item.upgrade(self)

	if J.Random.Int(3) == 0 then
		self.cursed = false
	end

	if self.resinBonus > 0 then
		self.resinBonus -= 1
	end

	self:updateLevel()
	self.curCharges = math.min(self.curCharges + 1, self.maxCharges)
	Item.updateQuickslot()

	return self
end

-- degrade(), and degrade(n) for n degrades
function Wand:degrade(n: number?): any
	if n ~= nil then
		return Item.degrade(self, n)
	end
	Item.degrade(self)

	self:updateLevel()
	Item.updateQuickslot()

	return self
end

function Wand:buffedLvl(): number
	local lvl = Item.buffedLvl(self)

	local charger = self.charger
	if charger ~= nil and charger.target ~= nil then
		local Dungeon = J.Dungeon
		local target = charger.target
		local Hero = J.Hero
		local Talent = J.Talent

		--inside staff, still need to apply degradation
		if
			target == Dungeon.hero
			and not Dungeon.hero.belongings:contains(self)
			and Dungeon.hero:buff(J.Degrade) ~= nil
		then
			lvl = J.Degrade.reduceLevel(lvl)
		end

		if target:buff(J.ScrollEmpower) ~= nil then
			lvl += 2
		end

		if self.curCharges == 1 and Class.isA(target, Hero) and target:hasTalent(Talent.DESPERATE_POWER) then
			lvl += target:pointsInTalent(Talent.DESPERATE_POWER)
		end

		local WildMagicTracker = J.WildMagic.WildMagicTracker
		if WildMagicTracker ~= nil and target:buff(WildMagicTracker) ~= nil then
			local bonus = 4 + target:pointsInTalent(Talent.WILD_POWER)
			if J.Random.Int(2) == 0 then
				bonus += 1
			end
			bonus = bonus // 2 -- +2/+2.5/+3/+3.5/+4 at 0/1/2/3/4 talent points

			local maxBonusLevel = 3 + target:pointsInTalent(Talent.WILD_POWER)
			if lvl < maxBonusLevel then
				lvl = math.min(lvl + bonus, maxBonusLevel)
			end
		end

		local buff = target:buff(J.WandOfMagicMissile.MagicCharge)
		if buff ~= nil and buff:level() > lvl then
			return buff:level()
		end
	end
	return lvl
end

function Wand:updateLevel()
	self.maxCharges = math.min(self:initialCharges() + self:level(), 10)
	self.curCharges = math.min(self.curCharges, self.maxCharges)
end

function Wand:initialCharges(): number
	return 2
end

function Wand:chargesPerCast(): number
	return 1
end

function Wand:fx(bolt: any, callback: () -> ())
	local curUser = Item.curUser
	local MagicMissile = J.MagicMissile
	MagicMissile.boltFromChar(
		curUser.sprite.parent,
		MagicMissile.MAGIC_MISSILE,
		curUser.sprite,
		bolt.collisionPos,
		callback
	)
	J.Sample.INSTANCE:play(J.Assets.Sounds.ZAP)
end

function Wand:staffFx(particle: any)
	particle:color(0xFFFFFF)
	particle.am = f32(0.3)
	particle:setLifespan(1)
	particle.speed:polar(J.Random.Float(J.PointF.PI2), 2)
	particle:setSize(1, 2)
	particle:radiateXY(f32(0.5))
end

function Wand:wandUsed()
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Buff = J.Buff
	local Messages = J.Messages
	local GLog = J.GLog
	local hero = Dungeon.hero
	local curUser = Item.curUser

	if not self:isIdentified() then
		local uses = math.min(self.availableUsesToID, Talent.itemIDSpeedFactor(hero, self))
		self.availableUsesToID = f32(self.availableUsesToID - uses)
		self.usesLeftToID = f32(self.usesLeftToID - uses)
		if self.usesLeftToID <= 0 or hero:pointsInTalent(Talent.SCHOLARS_INTUITION) == 2 then
			if shardPassiveIDDisabled() then
				if self.usesLeftToID > -1 then
					GLog.p(Messages.get(J.ShardOfOblivion, "identify_ready"), self:name())
				end
				self:setIDReady()
			else
				self:identify()
				GLog.p(Messages.get(Wand, "identify"))
				J.Badges.validateItemLevelAquired(self)
			end
		end
		if shardPassiveIDDisabled() then
			Buff.prolong(curUser, J.ShardOfOblivion.WandUseTracker, 50)
		end
	end

	--inside staff
	if self.charger ~= nil and self.charger.target == hero and not hero.belongings:contains(self) then
		if hero:hasTalent(Talent.EXCESS_CHARGE) and self.curCharges >= self.maxCharges then
			local shieldToGive =
				Jm.round(f32(f32(self:buffedLvl() * f32(0.67)) * hero:pointsInTalent(Talent.EXCESS_CHARGE)))
			Buff.affect(hero, J.Barrier):setShield(shieldToGive)
			hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shieldToGive), J.FloatingText.SHIELDING)
		end
	end

	self.curCharges -= if self.cursed then 1 else self:chargesPerCast()

	--remove magic charge at a higher priority, if we are benefiting from it are and not the
	--wand that just applied it
	local buff = curUser:buff(J.WandOfMagicMissile.MagicCharge)
	if
		buff ~= nil
		and buff:wandJustApplied() ~= self
		and buff:level() == self:buffedLvl()
		and self:buffedLvl() > Item.buffedLvl(self)
	then
		buff:detach()
	else
		local empower = curUser:buff(J.ScrollEmpower)
		if empower ~= nil then
			empower:use()
		end
	end

	--If hero owns wand but it isn't in belongings it must be in the staff
	if
		hero:hasTalent(Talent.EMPOWERED_STRIKE)
		and self.charger ~= nil
		and self.charger.target == hero
		and not hero.belongings:contains(self)
	then
		Buff.prolong(hero, Talent.EmpoweredStrikeTracker, 10)
	end

	if hero:hasTalent(Talent.LINGERING_MAGIC) and self.charger ~= nil and self.charger.target == hero then
		Buff.prolong(hero, Talent.LingeringMagicTracker, 5)
	end

	local HeroClass = J.HeroClass
	if hero.heroClass ~= HeroClass.CLERIC and hero:hasTalent(Talent.DIVINE_SENSE) then
		local DivineSenseTracker = J.DivineSense.DivineSenseTracker
		if DivineSenseTracker ~= nil then
			Buff.prolong(hero, DivineSenseTracker, hero:cooldown() + 1)
		end
	end

	-- 10/20/30%
	if
		hero.heroClass ~= HeroClass.CLERIC
		and hero:hasTalent(Talent.CLEANSE)
		and J.Random.Int(10) < hero:pointsInTalent(Talent.CLEANSE)
	then
		local removed = false
		for _, b in hero:buffs() do
			if b.type == Buff.buffType.NEGATIVE and not Class.isA(b, J.LostInventory) then
				b:detach()
				removed = true
			end
		end
		if removed then
			Class.make(J.Flare, 6, 32):color(0xFF4CD2, true):show(hero.sprite, 2)
		end
	end

	J.Invisibility.dispel()
	Item.updateQuickslot()

	curUser:spendAndNext(TIME_TO_ZAP)
end

function Wand:random(): any
	--+0: 66.67% (2/3)
	--+1: 26.67% (4/15)
	--+2: 6.67%  (1/15)
	local Random = J.Random
	local n = 0
	if Random.Int(3) == 0 then
		n += 1
		if Random.Int(5) == 0 then
			n += 1
		end
	end
	self:level(n)
	self.curCharges += n

	--30% chance to be cursed
	if Random.Float() < f32(0.3) then
		self.cursed = true
	end

	return self
end

function Wand:glowing(): any
	if self.resinBonus == 0 then
		return nil
	end

	return Class.make(J.ItemSprite.Glowing, 0xFFFFFF, f32(1 / self.resinBonus))
end

function Wand:value(): number
	local price = 75
	if self.cursed and self.cursedKnown then
		price = price // 2
	end
	if self.levelKnown then
		if self:level() > 0 then
			price *= (self:level() + 1)
		elseif self:level() < 0 then
			price = price // (1 - self:level())
		end
	end
	if price < 1 then
		price = 1
	end
	return price
end

local USES_LEFT_TO_ID = "uses_left_to_id"
local AVAILABLE_USES = "available_uses"
local CUR_CHARGES = "curCharges"
local CUR_CHARGE_KNOWN = "curChargeKnown"
local PARTIALCHARGE = "partialCharge"
local CURSE_INFUSION_BONUS = "curse_infusion_bonus"
local RESIN_BONUS = "resin_bonus"

function Wand:storeInBundle(bundle: any)
	Item.storeInBundle(self, bundle)
	bundle:put(USES_LEFT_TO_ID, self.usesLeftToID)
	bundle:put(AVAILABLE_USES, self.availableUsesToID)
	bundle:put(CUR_CHARGES, self.curCharges)
	bundle:put(CUR_CHARGE_KNOWN, self.curChargeKnown)
	bundle:put(PARTIALCHARGE, self.partialCharge)
	bundle:put(CURSE_INFUSION_BONUS, self.curseInfusionBonus)
	bundle:put(RESIN_BONUS, self.resinBonus)
end

function Wand:restoreFromBundle(bundle: any)
	Item.restoreFromBundle(self, bundle)
	self.usesLeftToID = bundle:getInt(USES_LEFT_TO_ID)
	self.availableUsesToID = bundle:getInt(AVAILABLE_USES)
	self.curseInfusionBonus = bundle:getBoolean(CURSE_INFUSION_BONUS)
	self.resinBonus = bundle:getInt(RESIN_BONUS)

	self:updateLevel()

	self.curCharges = bundle:getInt(CUR_CHARGES)
	self.curChargeKnown = bundle:getBoolean(CUR_CHARGE_KNOWN)
	self.partialCharge = bundle:getFloat(PARTIALCHARGE)
end

function Wand:reset()
	Item.reset(self)
	self.usesLeftToID = USES_TO_ID
	self.availableUsesToID = f32(USES_TO_ID / 2)
end

function Wand:collisionProperties(_target: number): number
	if self.cursed then
		return J.Ballistica.MAGIC_BOLT
	else
		return self._collisionProperties
	end
end

-- ---------- PlaceHolder ----------

local PlaceHolder = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand$PlaceHolder", Wand)
Wand.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	Wand.init(self)
	self._image = J.ItemSpriteSheet.WAND_HOLDER
end

function PlaceHolder:isSimilar(item: any): boolean
	return Class.isA(item, Wand)
end

function PlaceHolder:onZap(_attack: any) end
function PlaceHolder:onHit(_staff: any, _attacker: any, _defender: any, _damage: number) end

function PlaceHolder:info(): string
	return ""
end

-- ---------- the zapper ----------

local function onSelect(_: any, target: number?)
	if target == nil then
		return
	end

	--FIXME this safety check shouldn't be necessary
	--it would be better to eliminate the curItem static variable.
	local curWand
	if Class.isA(Item.curItem, Wand) then
		curWand = Item.curItem
	else
		return
	end

	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local Buff = J.Buff
	local GLog = J.GLog
	local Messages = J.Messages
	local Ballistica = J.Ballistica
	local Actor = J.Actor
	local curUser = Item.curUser
	local Sample = J.Sample

	local shot = Class.make(Ballistica, curUser.pos, target, curWand:collisionProperties(target))
	local cell = shot.collisionPos

	if target == curUser.pos or cell == curUser.pos then
		if target == curUser.pos and curUser:hasTalent(Talent.SHIELD_BATTERY) then
			if curUser:buff(J.MagicImmune) ~= nil then
				GLog.w(Messages.get(Wand, "no_magic"))
				return
			end

			if curWand.curCharges == 0 then
				GLog.w(Messages.get(Wand, "fizzles"))
				return
			end

			local shield = f32(curUser.HT * f32(f32(0.04) * curWand.curCharges))
			if curUser:pointsInTalent(Talent.SHIELD_BATTERY) == 2 then
				shield = f32(shield * f32(1.5))
			end
			Buff.affect(curUser, J.Barrier):setShield(Jm.round(shield))
			curUser.sprite:showStatusWithIcon(
				J.CharSprite.POSITIVE,
				tostring(Jm.round(shield)),
				J.FloatingText.SHIELDING
			)
			curWand.curCharges = 0
			curUser.sprite:operate(curUser.pos)
			Sample.INSTANCE:play(J.Assets.Sounds.CHARGEUP)
			J.ScrollOfRecharging.charge(curUser)
			Item.updateQuickslot()
			curUser:spendAndNext(Actor.TICK)
			return
		end
		GLog.i(Messages.get(Wand, "self_target"))
		return
	end

	curUser.sprite:zap(cell)

	--attempts to target the cell aimed at if something is there, otherwise targets the collision pos.
	local QuickSlotButton = J.QuickSlotButton
	if Actor.findChar(target) ~= nil then
		QuickSlotButton.target(Actor.findChar(target))
	else
		QuickSlotButton.target(Actor.findChar(cell))
	end

	if curWand:tryToZap(curUser, target) then
		curUser:busy()

		--backup barrier logic
		--This triggers before the wand zap, mostly so the barrier helps vs skeletons
		if
			curUser:hasTalent(Talent.BACKUP_BARRIER)
			and curWand.curCharges == curWand:chargesPerCast()
			and curWand.charger ~= nil
			and curWand.charger.target == curUser
		then
			local HeroClass = J.HeroClass
			local hero = Dungeon.hero
			--regular. If hero owns wand but it isn't in belongings it must be in the staff
			if curUser.heroClass == HeroClass.MAGE and not curUser.belongings:contains(curWand) then
				--grants 3/5 shielding
				local shieldToGive = 1 + 2 * hero:pointsInTalent(Talent.BACKUP_BARRIER)
				Buff.affect(hero, J.Barrier):setShield(shieldToGive)
				hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shieldToGive), J.FloatingText.SHIELDING)

			--metamorphed. Triggers if wand is highest level hero has
			elseif curUser.heroClass ~= HeroClass.MAGE then
				local highest = true
				for _, i in curUser.belongings:getAllItems(Wand) do
					if i:level() > curWand:level() then
						highest = false
					end
				end
				if highest then
					--grants 3/5 shielding
					local shieldToGive = 1 + 2 * hero:pointsInTalent(Talent.BACKUP_BARRIER)
					Buff.affect(hero, J.Barrier):setShield(shieldToGive)
					hero.sprite:showStatusWithIcon(
						J.CharSprite.POSITIVE,
						tostring(shieldToGive),
						J.FloatingText.SHIELDING
					)
				end
			end
		end

		if curWand.cursed then
			if not curWand.cursedKnown then
				GLog.n(Messages.get(Wand, "curse_discover", curWand:name()))
			end
			J.CursedWand.cursedZap(
				curWand,
				curUser,
				Class.make(Ballistica, curUser.pos, target, Ballistica.MAGIC_BOLT),
				function()
					curWand:wandUsed()
				end
			)
		else
			curWand:fx(shot, function()
				curWand:onZap(shot)
				if J.Random.Float() < J.WondrousResin.extraCurseEffectChance() then
					J.WondrousResin.forcePositive = true
					J.CursedWand.cursedZap(
						curWand,
						curUser,
						Class.make(Ballistica, curUser.pos, target, Ballistica.MAGIC_BOLT),
						function()
							J.WondrousResin.forcePositive = false
							curWand:wandUsed()
						end
					)
				else
					curWand:wandUsed()
				end
			end)
		end
		curWand.cursedKnown = true
	end
end

-- the original's static `zapper`, a CellSelector.Listener, made on first use
function Wand.getZapper(): any
	if Wand.zapper == nil then
		local Listener = J.CellSelector.Listener
		local z = Class.make(Listener)
		z.onSelect = onSelect
		z.prompt = function(_: any): string
			return J.Messages.get(Wand, "prompt")
		end
		Wand.zapper = z
	end
	return Wand.zapper
end

-- ---------- Charger ----------

local Buff = J.Buff
local Charger = Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.wands.Wand$Charger", Buff))
Wand.Charger = Charger

local BASE_CHARGE_DELAY = 10
local SCALING_CHARGE_ADDITION = 40
local NORMAL_SCALE_FACTOR = f32(0.875)

local CHARGE_BUFF_BONUS = f32(0.25)

-- new Charger(), made by its wand
function Charger:init(wand: any)
	Buff.init(self)
	self._wand = wand
	self.scalingFactor = NORMAL_SCALE_FACTOR
end

function Charger:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		--if we're loading in and the hero has partially spent a turn, delay for 1 turn
		if Class.isA(target, J.Hero) and J.Dungeon.hero == nil and self:cooldown() == 0 and target:cooldown() > 0 then
			self:spend(J.Actor.TICK)
		end
		return true
	end
	return false
end

function Charger:act(): boolean
	local wand = self._wand
	if wand.curCharges < wand.maxCharges and self.target:buff(J.MagicImmune) == nil then
		self:recharge()
	end

	while wand.partialCharge >= 1 and wand.curCharges < wand.maxCharges do
		wand.partialCharge = f32(wand.partialCharge - 1)
		wand.curCharges += 1
		Item.updateQuickslot()
	end

	if wand.curCharges == wand.maxCharges then
		wand.partialCharge = 0
	end

	self:spend(J.Actor.TICK)

	return true
end

function Charger:recharge()
	local wand = self._wand
	local target = self.target
	local missingCharges = wand.maxCharges - wand.curCharges
	missingCharges = math.max(0, missingCharges)

	local turnsToCharge = f32(BASE_CHARGE_DELAY + (SCALING_CHARGE_ADDITION * self.scalingFactor ^ missingCharges))

	if J.Regeneration.regenOn() then
		local chargeToGain = f32(1 / turnsToCharge)
		chargeToGain = f32(chargeToGain * ringOfEnergyMultiplier(target))

		local Hero = J.Hero
		local Talent = J.Talent
		if
			Class.isA(target, Hero)
			and target.heroClass ~= J.HeroClass.CLERIC
			and target:hasTalent(Talent.LIGHT_READING)
		then
			chargeToGain =
				f32(chargeToGain * f32(1 + f32(f32(f32(0.2) * target:pointsInTalent(Talent.LIGHT_READING)) / 3)))
		end

		wand.partialCharge = f32(wand.partialCharge + chargeToGain)
	end

	for _, bonus in target:buffs(J.Recharging) do
		if bonus ~= nil and bonus:remainder() > 0 then
			wand.partialCharge = f32(wand.partialCharge + f32(CHARGE_BUFF_BONUS * bonus:remainder()))
		end
	end
end

function Charger:wand(): any
	return self._wand
end

function Charger:gainCharge(charge: number)
	local wand = self._wand
	if wand.curCharges < wand.maxCharges then
		wand.partialCharge = f32(wand.partialCharge + charge)
		while wand.partialCharge >= 1 do
			wand.curCharges += 1
			wand.partialCharge = f32(wand.partialCharge - 1)
		end
		if wand.curCharges >= wand.maxCharges then
			wand.partialCharge = 0
			wand.curCharges = wand.maxCharges
		end
		Item.updateQuickslot()
	end
end

function Charger:setScaleFactor(value: number)
	self.scalingFactor = value
end

return Wand
