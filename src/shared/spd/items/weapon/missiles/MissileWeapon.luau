-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/MissileWeapon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `setID` is a long of any 64 bits, a Long.box (docs/PORTING.md section 5). The original draws it
-- from a SecureRandom, which no seed decides; here it comes from a clock-seeded java.util.Random,
-- never from the Random stack. Set ids are interned (MissileWeapon.setIdOf), one box per value,
-- so UpgradedSetTracker's HashMaps, which the emulation keys by identity for tables, find them
-- (Java's keys are Longs compared by value); those maps iterate in insertion order rather than
-- Long's hash order, which only changes the order of the set ids in a save.
--
-- min(), max(), upgrade(), enchant() and durabilityPerUse() take their overloads as Weapon's do
-- (no argument is the original's no-argument method). The ring and trinket hooks give their
-- values with no ring or trinket until those packages are ported.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local Long = J.Long

local f32 = Jm.f32

local Weapon = J.Weapon
local MissileWeapon = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.MissileWeapon", Weapon)

MissileWeapon.MAX_DURABILITY = 100

-- one box per set id value (see the header)
local ids: { [string]: any } = setmetatable({}, { __mode = "v" }) :: any
function MissileWeapon.setIdOf(hi: number, lo: number): any
	local key = hi .. ":" .. lo
	local box = ids[key]
	if box == nil then
		box = Long.box(hi, lo)
		ids[key] = box
	end
	return box
end
local setIdOf = MissileWeapon.setIdOf

local function boxedNumber(n: number): any
	return setIdOf(Long.fromNumber(n))
end

-- new SecureRandom().nextLong()
local function secureRandomLong(): any
	return setIdOf(J.Random.JRandom.unseeded():nextLongHalves())
end

local function durabilityMultiplier(hero: any): number
	return J.RingOfSharpshooting.durabilityMultiplier(hero)
end
-- ParchmentScrap's multipliers and ShardOfOblivion.passiveIDDisabled() with no trinket
local function curseChanceMultiplier(): number
	return J.ParchmentScrap.curseChanceMultiplier()
end
local function enchantChanceMultiplier(): number
	return J.ParchmentScrap.enchantChanceMultiplier()
end
local function passiveIDDisabled(): boolean
	return J.ShardOfOblivion.passiveIDDisabled()
end

function MissileWeapon:init()
	Weapon.init(self)
	self.stackable = true
	self._quantity = self:defaultQuantity()

	self.bones = true

	self._defaultAction = J.Item.AC_THROW
	self.usesTargeting = true

	--TODO maybe make this like actor IDs, instead of random? collisions unlikely, but it's messy
	self.setID = secureRandomLong()

	--whether or not this instance of the item exists purely to trigger its effect. i.e. no dropping
	self.spawnedForEffect = false

	self.sticky = true

	self.durability = MissileWeapon.MAX_DURABILITY
	self.baseUses = 8

	self.holster = false

	--used to reduce durability from the source weapon stack, rather than the one being thrown.
	self.parent = nil

	self.tier = 0

	--mainly used to track warnings relating to throwing the last upgraded one, not super accurate
	self.extraThrownLeft = false

	--classes that add steps onto durabilityPerUse can turn rounding off, to do their own rounding after more logic
	self.useRoundingInDurabilityCalc = true
end

function MissileWeapon:usesToID(): number
	return 10 --half of a melee weapon
end

-- min() and min(lvl)
function MissileWeapon:min(lvl: number?): number
	if lvl ~= nil then
		return 2 * self.tier --base
			+ lvl --level scaling
	end
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil then
		return math.max(0, self:min(self:buffedLvl() + J.RingOfSharpshooting.levelDamageBonus(Dungeon.hero)))
	else
		return math.max(0, self:min(self:buffedLvl()))
	end
end

-- max() and max(lvl)
function MissileWeapon:max(lvl: number?): number
	if lvl ~= nil then
		return 5 * self.tier --base
			+ self.tier * lvl --level scaling
	end
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil then
		return math.max(0, self:max(self:buffedLvl() + J.RingOfSharpshooting.levelDamageBonus(Dungeon.hero)))
	else
		return math.max(0, self:max(self:buffedLvl()))
	end
end

-- STRReq() and STRReq(lvl)
function MissileWeapon:STRReq(lvl: number?): number
	if lvl == nil then
		return Weapon.STRReq(self)
	end
	local req = Weapon.STRReq_(self.tier, lvl) - 1 --1 less str than normal for their tier
	if self.masteryPotionBonus then
		req -= 2
	end
	return req
end

--use the parent item if this has been thrown from a parent
function MissileWeapon:buffedLvl(): number
	if self.parent ~= nil then
		return self.parent:buffedLvl()
	else
		return Weapon.buffedLvl(self)
	end
end

local bundleRestoring = false

-- upgrade(), upgrade(enchant), and upgrade(n) for n upgrades
function MissileWeapon:upgrade(enchant: any?): any
	if type(enchant) == "number" then
		return Weapon.upgrade(self, enchant)
	end
	local Buff = J.Buff
	local Dungeon = J.Dungeon
	if enchant == nil then
		if not bundleRestoring then
			self.durability = MissileWeapon.MAX_DURABILITY
			self.extraThrownLeft = false
			self._quantity = self:defaultQuantity()
			Buff.affect(Dungeon.hero, MissileWeapon.UpgradedSetTracker).levelThresholds
				:put(self.setID, self:trueLevel() + 1)
		end
		return Weapon.upgrade(self)
	end

	if not bundleRestoring then
		self.durability = MissileWeapon.MAX_DURABILITY
		self.extraThrownLeft = false
		self._quantity = self:defaultQuantity()
		Buff.affect(Dungeon.hero, MissileWeapon.UpgradedSetTracker).levelThresholds
			:put(self.setID, self:trueLevel() + 1)
	end
	--thrown weapons don't get curse weakened
	local wasCursed = self.cursed
	Weapon.upgrade(self, enchant)
	if wasCursed and self:hasCurseEnchant() then
		self.cursed = wasCursed
	end
	return self
end

function MissileWeapon:actions(hero: any): any
	local actions = Weapon.actions(self, hero)
	actions:remove(J.EquipableItem.AC_EQUIP)
	return actions
end

function MissileWeapon:collect(container: any?): boolean
	if container == nil then
		return J.Item.collect(self)
	end
	if Class.isA(container, J.MagicalHolster) then
		self.holster = true
	end
	return Weapon.collect(self, container)
end

function MissileWeapon:isSimilar(item: any): boolean
	return self:trueLevel() == item:trueLevel()
		and Class.of(self) == Class.of(item)
		and Long.equals(self.setID, item.setID)
end

function MissileWeapon:throwPos(user: any, dst: number): number
	local Dungeon = J.Dungeon
	local projecting = 0
	local Projecting = J.Projecting
	if self:hasEnchant(Projecting, user) then
		projecting += 4
	end
	local SpiritBow = J.SpiritBow
	local SpiritArrow = J.SpiritBow.SpiritArrow
	if not Class.isA(self, SpiritArrow) and J.Random.Int(3) < user:pointsInTalent(J.Talent.SHARED_ENCHANTMENT) then
		local bow = Dungeon.hero.belongings:getItem(SpiritBow)
		if bow ~= nil and bow:hasEnchant(Projecting, user) then
			projecting += 4
		end
	end

	if
		projecting > 0
		and (Dungeon.level.passable[dst] or Dungeon.level.avoid[dst] or J.Actor.findChar(dst) ~= nil)
		and Dungeon.level:distance(user.pos, dst)
			<= Jm.round(f32(projecting * Weapon.Enchantment.genericProcChanceMultiplier(user)))
	then
		return dst
	else
		return Weapon.throwPos(self, user, dst)
	end
end

function MissileWeapon:accuracyFactor(owner: any, target: any): number
	local accFactor = Weapon.accuracyFactor(self, owner, target)

	accFactor = f32(accFactor * self:adjacentAccFactor(owner, target))

	return accFactor
end

function MissileWeapon:adjacentAccFactor(owner: any, target: any): number
	if J.Dungeon.level:adjacent(owner.pos, target.pos) then
		if Class.isA(owner, J.Hero) then
			return f32(f32(0.5) + f32(f32(0.25) * owner:pointsInTalent(J.Talent.POINT_BLANK)))
		else
			return f32(0.5)
		end
	else
		return f32(1.5)
	end
end

function MissileWeapon:doThrow(hero: any)
	self.parent = nil --reset parent before throwing, just in case
	if
		(
			(self.levelKnown and self:level() > 0)
			or self:hasGoodEnchant()
			or self.masteryPotionBonus
			or self.enchantHardened
		)
		and not self.extraThrownLeft
		and self:quantity() == 1
		and self:durabilityLeft() <= self:durabilityPerUse()
	then
		local Messages = J.Messages
		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:title()),
			Messages.get(MissileWeapon, "break_upgraded_warn_desc"),
			Messages.get(MissileWeapon, "break_upgraded_warn_yes"),
			Messages.get(MissileWeapon, "break_upgraded_warn_no")
		)
		wnd.onSelect = function(_this: any, index: number)
			if index == 0 then
				Weapon.doThrow(self, hero)
			else
				J.QuickSlotButton.cancel()
				J.InventoryPane.cancelTargeting()
			end
		end
		wnd.onBackPressed = function(this: any)
			WndOptions.onBackPressed(this)
			J.QuickSlotButton.cancel()
			J.InventoryPane.cancelTargeting()
		end
		J.GameScene.show(wnd)
	else
		Weapon.doThrow(self, hero)
	end
end

function MissileWeapon:onThrow(cell: number)
	local Actor = J.Actor
	local curUser = J.Item.curUser
	local enemy = Actor.findChar(cell)
	if enemy == nil or enemy == curUser then
		self.parent = nil

		--metamorphed seer shot logic
		local Talent = J.Talent
		if
			curUser:hasTalent(Talent.SEER_SHOT)
			and curUser.heroClass ~= J.HeroClass.HUNTRESS
			and curUser:buff(Talent.SeerShotCooldown) == nil
		then
			if Actor.findChar(cell) == nil then
				local Buff = J.Buff
				local a = Buff.affect(curUser, J.RevealedArea, 5 * curUser:pointsInTalent(Talent.SEER_SHOT))
				a.depth = J.Dungeon.depth
				a.pos = cell
				Buff.affect(curUser, Talent.SeerShotCooldown, 20)
			end
		end

		if not self.spawnedForEffect then
			Weapon.onThrow(self, cell)
		end
	else
		if not curUser:shoot(enemy, self) then
			self:rangedMiss(cell)
		else
			self:rangedHit(enemy, cell)
		end
	end
end

function MissileWeapon:proc(attacker: any, defender: any, damage: number): number
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	if attacker == Dungeon.hero and J.Random.Int(3) < Dungeon.hero:pointsInTalent(Talent.SHARED_ENCHANTMENT) then
		local bow = Dungeon.hero.belongings:getItem(J.SpiritBow)
		if bow ~= nil and bow.enchantment ~= nil and Dungeon.hero:buff(J.MagicImmune) == nil then
			if Class.isA(bow.enchantment, J.Crystal) then
				--crystal specifically needs to proc on the bow, but it's just based on dmg so it doesn't really matter
				damage = bow.enchantment:proc(bow, attacker, defender, damage)
			else
				damage = bow.enchantment:proc(self, attacker, defender, damage)
			end
		end
	end

	if (self.cursed or self:hasCurseEnchant()) and not self.cursedKnown then
		J.GLog.n(J.Messages.get(self, "curse_discover"))
	end
	self.cursedKnown = true
	if self.parent ~= nil then
		self.parent.cursedKnown = true
	end

	--instant ID with the right talent
	if attacker == Dungeon.hero and Dungeon.hero:pointsInTalent(Talent.SURVIVALISTS_INTUITION) == 2 then
		self.usesLeftToID = math.min(self.usesLeftToID, 0)
		self.availableUsesToID = math.max(self.usesLeftToID, 0)
	end

	local result = Weapon.proc(self, attacker, defender, damage)

	--handle ID progress over parent/child
	local parent = self.parent
	if parent ~= nil and parent.usesLeftToID > self.usesLeftToID then
		local diff = f32(parent.usesLeftToID - self.usesLeftToID)
		parent.usesLeftToID = f32(parent.usesLeftToID - diff)
		parent.availableUsesToID = f32(parent.availableUsesToID - diff)
		if self.usesLeftToID <= 0 then
			if passiveIDDisabled() then
				parent:setIDReady()
			else
				parent:identify()
			end
		end
	elseif parent ~= nil and self:isIdentified() and not parent:isIdentified() then
		parent:identify()
	end

	if attacker == Dungeon.hero and not self:isIdentified() and passiveIDDisabled() then
		J.Buff.prolong(Dungeon.hero, J.ShardOfOblivion.ThrownUseTracker, 50)
	end

	return result
end

function MissileWeapon:virtual(): any
	local item = Weapon.virtual(self)

	item.setID = self.setID

	return item
end

function MissileWeapon:defaultQuantity(): number
	return 3
end

function MissileWeapon:random(): any
	local Random = J.Random
	--+0: 75% (3/4)
	--+1: 20% (4/20)
	--+2: 5%  (1/20)
	local n = 0
	if Random.Int(4) == 0 then
		n += 1
		if Random.Int(5) == 0 then
			n += 1
		end
	end
	self:level(n)

	--we use a separate RNG here so that variance due to things like parchment scrap
	--does not affect levelgen
	Random.pushGenerator(Random.Long())

	--30% chance to be cursed
	--10% chance to be enchanted
	local effectRoll = Random.Float()
	if effectRoll < f32(f32(0.3) * curseChanceMultiplier()) then
		self:enchant(Weapon.Enchantment.randomCurse())
		self.cursed = true
	elseif effectRoll >= f32(1 - f32(f32(0.1) * enchantChanceMultiplier())) then
		self:enchant()
	end

	Random.popGenerator()

	return self
end

function MissileWeapon:status(): string?
	--show quantity even when it is 1
	return string.format("%d", self._quantity)
end

function MissileWeapon:castDelay(user: any, cell: number): number
	local Actor = J.Actor
	if Actor.findChar(cell) ~= nil and Actor.findChar(cell) ~= user then
		return self:delayFactor(user)
	else
		return Weapon.castDelay(self, user, cell)
	end
end

function MissileWeapon:rangedHit(enemy: any, cell: number)
	self:decrementDurability()
	if self.durability > 0 and not self.spawnedForEffect then
		--ALL projectiles stick to the vault boss elemental, as it has custom logic for it
		local doesStick = self.sticky or Class.isA(enemy, J.VaultBossElemental)
		--attempt to stick the missile weapon to the enemy, just drop it if we can't.
		if doesStick and enemy ~= nil and enemy:isActive() and enemy.alignment ~= J.Char.Alignment.ALLY then
			local p = J.Buff.affect(enemy, J.PinCushion)
			if p.target == enemy then
				p:stick(self)
				return
			end
		end
		J.Dungeon.level:drop(self, cell).sprite:drop()
	end
end

function MissileWeapon:rangedMiss(cell: number)
	self.parent = nil
	if not self.spawnedForEffect then
		Weapon.onThrow(self, cell)
	end
end

function MissileWeapon:durabilityLeft(): number
	return self.durability
end

function MissileWeapon:repair(amount: number)
	self.durability = f32(self.durability + amount)
	self.durability = math.min(self.durability, MissileWeapon.MAX_DURABILITY)
end

function MissileWeapon:damage(amount: number)
	self.durability = f32(self.durability - amount)
	self.durability = math.max(self.durability, 1) --cannot break from doing this
end

-- durabilityPerUse() and durabilityPerUse(level)
function MissileWeapon:durabilityPerUse(level: number?): number
	if level == nil then
		return self:durabilityPerUse(self:level())
	end
	local usages = f32(self.baseUses * f32(f32(1.5) ^ level))

	--+50%/75% durability
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Dungeon.hero:hasTalent(J.Talent.DURABLE_PROJECTILES) then
		local points = Dungeon.hero:pointsInTalent(J.Talent.DURABLE_PROJECTILES)
		usages = f32(usages * f32(f32(1.25) + f32(f32(0.25) * points)))
	end
	if self.holster then
		usages = f32(usages * J.MagicalHolster.HOLSTER_DURABILITY_FACTOR)
	end

	--+50% durability on speed aug, -33% durability on damage aug
	usages = f32(usages / self.augment:delayFactor(1))

	if Dungeon.hero ~= nil then
		usages = f32(usages * durabilityMultiplier(Dungeon.hero))
	end

	if Class.isA(self.enchantment, J.Crystal) then
		usages = math.min(f32(usages / 2), 30) --cannot exceed 30 uses with crystal enchant
	end

	--at 100 uses, items just last forever.
	if usages >= 100 then
		return 0
	end

	if self.useRoundingInDurabilityCalc then
		usages = Jm.round(usages)
		--add a tiny amount to account for rounding error for calculations like 1/3
		return f32(f32(MissileWeapon.MAX_DURABILITY / usages) + f32(0.001))
	else
		--rounding can be disabled for classes that override durability per use
		return f32(MissileWeapon.MAX_DURABILITY / usages)
	end
end

-- enchant(ench), and enchant() for a random one (Weapon's, which comes back here with it)
function MissileWeapon:enchant(...: any): any
	if select("#", ...) == 0 then
		return Weapon.enchant(self)
	end
	local ench = ...
	local Buff = J.Buff
	local Dungeon = J.Dungeon
	local Crystal = J.Crystal
	if Class.isA(ench, Crystal) then
		ench:setThrownWep()
		--start repairing if thrown wep was already damaged
		if self.durability < MissileWeapon.MAX_DURABILITY then
			Buff.affect(Dungeon.hero, Crystal.CrystalRepair)
		end
	end
	if ench == nil then
		Buff.affect(Dungeon.hero, MissileWeapon.UpgradedSetTracker).appliedEnchants:remove(self.setID)
	else
		Buff.affect(Dungeon.hero, MissileWeapon.UpgradedSetTracker).appliedEnchants:put(self.setID, Class.of(ench))
	end
	return Weapon.enchant(self, ench)
end

function MissileWeapon:decrementDurability()
	local Messages = J.Messages
	local GLog = J.GLog
	--if this weapon was thrown from a source stack, degrade that stack.
	--unless a weapon is about to break, then break the one being thrown
	local parent = self.parent
	if parent ~= nil then
		if parent.durability <= parent:durabilityPerUse() then
			self.durability = 0
			parent.durability = MissileWeapon.MAX_DURABILITY
			parent.extraThrownLeft = false
			if parent:durabilityPerUse() < 100 then
				GLog.n(Messages.get(self, "has_broken"))
			end
		else
			parent.durability = f32(parent.durability - parent:durabilityPerUse())
			if parent.durability > 0 and parent.durability <= parent:durabilityPerUse() then
				GLog.w(Messages.get(self, "about_to_break"))
			end
		end
		self.parent = nil
	else
		self.durability = f32(self.durability - self:durabilityPerUse())
		if self.durability > 0 and self.durability <= self:durabilityPerUse() then
			GLog.w(Messages.get(self, "about_to_break"))
		elseif self:durabilityPerUse() < 100 and self.durability <= 0 then
			GLog.n(Messages.get(self, "has_broken"))
		end
	end
end

function MissileWeapon:damageRoll(owner: any): number
	local damage = self.augment:damageFactor(Weapon.damageRoll(self, owner))

	if Class.isA(owner, J.Hero) then
		local exStr = owner:STR() - self:STRReq()
		if exStr > 0 then
			damage += J.Hero.heroDamageIntRange(0, exStr)
		end
		local Momentum = J.Momentum
		if owner:buff(Momentum) ~= nil and owner:buff(Momentum):freerunning() then
			damage =
				Jm.round(f32(damage * f32(1 + f32(f32(0.15) * owner:pointsInTalent(J.Talent.PROJECTILE_MOMENTUM)))))
		end
	end

	return damage
end

function MissileWeapon:reset()
	Weapon.reset(self)
	self.durability = MissileWeapon.MAX_DURABILITY
end

function MissileWeapon:merge(other: any): any
	Weapon.merge(self, other)
	if self:isSimilar(other) then
		self.extraThrownLeft = false

		self.durability = f32(self.durability + other.durability)
		self.durability = f32(self.durability - MissileWeapon.MAX_DURABILITY)
		while self.durability <= 0 do
			self._quantity -= 1
			self.durability = f32(self.durability + MissileWeapon.MAX_DURABILITY)
		end

		--hashcode check is for pre-3.2 saves, 0 check is for darts
		if
			self._quantity > self:defaultQuantity()
			and not Long.equals(self.setID, boxedNumber(0))
			and not Long.equals(self.setID, boxedNumber(Jm.hashString(Class.simpleName(Class.of(self) :: any))))
		then
			self._quantity = self:defaultQuantity()
			self.durability = MissileWeapon.MAX_DURABILITY
		end

		self.levelKnown = self.levelKnown or other.levelKnown
		self.cursedKnown = self.cursedKnown or other.cursedKnown
		if other:readyToIdentify() then
			self:setIDReady()
		end

		self.masteryPotionBonus = self.masteryPotionBonus or other.masteryPotionBonus
		self.enchantHardened = self.enchantHardened or other.enchantHardened

		--if other has a curse/enchant status that's a higher priority, copy it. in the following order:
		--curse infused
		if not self.curseInfusionBonus and other.curseInfusionBonus and other:hasCurseEnchant() then
			self.enchantment = other.enchantment
			self.curseInfusionBonus = true
			self.cursed = self.cursed or other.cursed
		elseif
			--enchanted
			(not self.curseInfusionBonus and not self:hasGoodEnchant() and other:hasGoodEnchant())
			--nothing (the original's third branch, with the same body)
			or (not self.curseInfusionBonus and self:hasCurseEnchant() and not other:hasCurseEnchant())
		then
			self.enchantment = other.enchantment
			self.cursed = other.cursed
		end
		--cursed (no copy as other cannot have a higher priority status)

		--special case for explosive, as it tracks a variable
		local Explosive = J.Explosive
		if Class.isA(other.enchantment, Explosive) and Class.isA(self.enchantment, Explosive) then
			self.enchantment:merge(other.enchantment)
		end
	end
	return self
end

function MissileWeapon:split(amount: number): any
	bundleRestoring = true
	local split = Weapon.split(self, amount)
	bundleRestoring = false

	--unless the thrown weapon will break, split off a max durability item and
	--have it reduce the durability of the main stack. Cleaner to the player this way
	if split ~= nil then
		local m = split
		m.durability = MissileWeapon.MAX_DURABILITY
		m.parent = self
		m.extraThrownLeft = true
		self.extraThrownLeft = true

		--explosive durability is tracked only in the parent
		if Class.isA(m.enchantment, J.Explosive) then
			m.enchantment:clear()
		end
	end

	return split
end

function MissileWeapon:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		pos = hero.pos
	end
	self.parent = nil
	local UpgradedSetTracker = MissileWeapon.UpgradedSetTracker
	if not UpgradedSetTracker.pickupValid(hero, self) then
		J.Sample.INSTANCE:play(J.Assets.Sounds.ITEM)
		hero:spendAndNext(self:pickupDelay())
		J.GLog.w(J.Messages.get(self, "dust"))
		self:quantity(0)
		return true
	else
		self.extraThrownLeft = false
		UpgradedSetTracker.filterEnchantOnPickup(hero, self)
		return Weapon.doPickUp(self, hero, pos)
	end
end

function MissileWeapon:isIdentified(): boolean
	return self.levelKnown and self.cursedKnown
end

function MissileWeapon:info(): string
	local info = Weapon.info(self)

	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self.levelKnown then
		info ..= "\n\n" .. Messages.get(
			MissileWeapon,
			"stats_known",
			self.tier,
			self.augment:damageFactor(self:min()),
			self.augment:damageFactor(self:max()),
			self:STRReq()
		)
		if Dungeon.hero ~= nil then
			if self:STRReq() > Dungeon.hero:STR() then
				info ..= " " .. Messages.get(Weapon, "too_heavy")
			elseif Dungeon.hero:STR() > self:STRReq() then
				info ..= " " .. Messages.get(Weapon, "excess_str", Dungeon.hero:STR() - self:STRReq())
			end
		end
	else
		info ..= "\n\n" .. Messages.get(
			MissileWeapon,
			"stats_unknown",
			self.tier,
			self:min(0),
			self:max(0),
			self:STRReq(0)
		)
		if Dungeon.hero ~= nil and self:STRReq(0) > Dungeon.hero:STR() then
			info ..= " " .. Messages.get(MissileWeapon, "probably_too_heavy")
		end
	end

	if self.enchantment ~= nil and (self.cursedKnown or not self.enchantment:curse()) then
		info ..= "\n\n" .. Messages.capitalize(Messages.get(Weapon, "enchanted", self.enchantment:name()))
		if self.enchantHardened then
			info ..= " " .. Messages.get(Weapon, "enchant_hardened")
		end
		info ..= " " .. self.enchantment:desc()
	elseif self.enchantHardened then
		info ..= "\n\n" .. Messages.get(Weapon, "hardened_no_enchant")
	end

	if self.cursedKnown and self.cursed then
		info ..= "\n\n" .. Messages.get(Weapon, "cursed")
	elseif not self:isIdentified() and self.cursedKnown then
		info ..= "\n\n" .. Messages.get(Weapon, "not_cursed")
	end

	info ..= "\n\n"
	local statsInfo = self:statsInfo()
	if statsInfo ~= "" then
		info ..= statsInfo .. " "
	end
	info ..= Messages.get(MissileWeapon, "distance")

	local Augment = Weapon.Augment
	if self.augment == Augment.SPEED then
		info ..= " " .. Messages.get(Weapon, "faster")
	elseif self.augment == Augment.DAMAGE then
		info ..= " " .. Messages.get(Weapon, "stronger")
	end

	local MAX_DURABILITY = MissileWeapon.MAX_DURABILITY
	if self.levelKnown then
		if self:durabilityPerUse() > 0 then
			info ..= "\n\n" .. Messages.get(
				self,
				"uses_left",
				Jm.toInt(math.ceil(f32(self.durability / self:durabilityPerUse()))),
				Jm.toInt(math.ceil(f32(MAX_DURABILITY / self:durabilityPerUse())))
			)
		else
			info ..= "\n\n" .. Messages.get(self, "unlimited_uses")
		end
	else
		if self:durabilityPerUse(0) > 0 then
			info ..= "\n\n" .. Messages.get(
				self,
				"unknown_uses",
				Jm.toInt(math.ceil(f32(MAX_DURABILITY / self:durabilityPerUse(0))))
			)
		else
			info ..= "\n\n" .. Messages.get(self, "unlimited_uses")
		end
	end

	return info
end

function MissileWeapon:statsInfo(): string
	return J.Messages.get(self, "stats_desc")
end

function MissileWeapon:value(): number
	local price = 5 * self.tier * self._quantity
	if self:hasGoodEnchant() then
		price = Jm.toInt(price * 1.5)
	end
	if self.cursedKnown and (self.cursed or self:hasCurseEnchant()) then
		price = Jm.idiv(price, 2)
	end
	if self.levelKnown and self:level() > 0 then
		price *= (self:level() + 1)
	end
	if price < 1 then
		price = 1
	end
	return price
end

local SET_ID = "set_id"

local SPAWNED = "spawned"
local DURABILITY = "durability"
local EXTRA_LEFT = "extra_left"

function MissileWeapon:storeInBundle(bundle: any)
	Weapon.storeInBundle(self, bundle)
	bundle:put(SET_ID, self.setID)
	bundle:put(SPAWNED, self.spawnedForEffect)
	bundle:put(DURABILITY, self.durability)
	bundle:put(EXTRA_LEFT, self.extraThrownLeft)
end

function MissileWeapon:restoreFromBundle(bundle: any)
	bundleRestoring = true
	Weapon.restoreFromBundle(self, bundle)
	bundleRestoring = false

	if bundle:contains(SET_ID) then
		self.setID = setIdOf(bundle:getLongHalves(SET_ID))
	--pre v3.2.0 logic
	else
		--if we have a higher than 0 level, assume that this was a solitary thrown wep upgrade
		--turn it into a set of full quantity
		if self:level() > 0 then
			--set ID will be a random long
			self._quantity = self:defaultQuantity()

		--otherwise treat all currently spawned thrown weapons of the same class as if they are part of the same set
		--darts already do this though and need no conversion
		elseif not Class.isA(self, J.Dart) then
			self.levelKnown = true
			self.cursedKnown = true
			self.setID = boxedNumber(Jm.hashString(Class.simpleName(Class.of(self) :: any)))
		end
	end

	self.spawnedForEffect = bundle:getBoolean(SPAWNED)
	self.durability = bundle:getFloat(DURABILITY)
	self.extraThrownLeft = bundle:getBoolean(EXTRA_LEFT)
end

-- ---------- PlaceHolder ----------

local PlaceHolder =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.MissileWeapon$PlaceHolder", MissileWeapon)
MissileWeapon.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.MISSILE_HOLDER or 0
end

function PlaceHolder:isSimilar(item: any): boolean
	--yes, even though it uses a dart outline
	return Class.isA(item, MissileWeapon) and not Class.isA(item, J.Dart)
end

function PlaceHolder:status(): string?
	return nil
end

function PlaceHolder:info(): string
	return ""
end

-- ---------- UpgradedSetTracker ----------

--also used by liquid metal crafting to track when a set is consumed
local Buff = J.Buff
local UpgradedSetTracker =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.MissileWeapon$UpgradedSetTracker", Buff)
MissileWeapon.UpgradedSetTracker = UpgradedSetTracker

function UpgradedSetTracker:init()
	Buff.init(self)
	self.revivePersists = true

	self.levelThresholds = Class.make(J.HashMap)
	self.appliedEnchants = Class.make(J.HashMap)
end

function UpgradedSetTracker.pickupValid(h: any, w: any): boolean
	if h:buff(UpgradedSetTracker) ~= nil then
		local levelThresholds = h:buff(UpgradedSetTracker).levelThresholds
		if levelThresholds:containsKey(w.setID) then
			return w:trueLevel() >= levelThresholds:get(w.setID)
		end
		return true
	end
	return true
end

--if a picked up thrown weapon has an enchant that doesn't match with the most recent application
-- we cleanse it, to prevent exploits. Currently this assumes enchants are only ever cleared via upgrading
function UpgradedSetTracker.filterEnchantOnPickup(h: any, w: any)
	if h:buff(UpgradedSetTracker) ~= nil then
		local enchantCLS = h:buff(UpgradedSetTracker).appliedEnchants:get(w.setID)
		if enchantCLS ~= nil and w.enchantment ~= nil and Class.of(w.enchantment) ~= enchantCLS then
			w.enchantment = nil
			w.curseInfusionBonus = false --must be false as no enchantment
		end
	end
end

UpgradedSetTracker.SET_IDS = "set_ids"
UpgradedSetTracker.SET_LEVELS = "set_levels"

UpgradedSetTracker.SET_IDS_ENCHANTS = "set_ids_enchants"
UpgradedSetTracker.SET_ENCHANTS = "set_enchants"

function UpgradedSetTracker:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	local JArray = J.JArray
	local IDs = JArray.new(self.levelThresholds:size())
	local levels = JArray.new(self.levelThresholds:size(), 0)
	local i = 0
	for _, ID in self.levelThresholds:keySet() do
		IDs[i] = ID
		levels[i] = self.levelThresholds:get(ID)
		i += 1
	end
	bundle:put(UpgradedSetTracker.SET_IDS, IDs)
	bundle:put(UpgradedSetTracker.SET_LEVELS, levels)

	IDs = JArray.new(self.appliedEnchants:size())
	local enchants = JArray.new(self.appliedEnchants:size())
	i = 0
	for _, ID in self.appliedEnchants:keySet() do
		IDs[i] = ID
		enchants[i] = self.appliedEnchants:get(ID)
		i += 1
	end
	bundle:put(UpgradedSetTracker.SET_IDS_ENCHANTS, IDs)
	bundle:put(UpgradedSetTracker.SET_ENCHANTS, enchants)
end

function UpgradedSetTracker:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	local IDs = bundle:getBoxedLongArray(UpgradedSetTracker.SET_IDS)
	local levels = bundle:getIntArray(UpgradedSetTracker.SET_LEVELS)
	self.levelThresholds:clear()
	for i = 0, IDs.length - 1 do
		self.levelThresholds:put(setIdOf(Long.unbox(IDs[i])), levels[i])
	end

	-- pre-v4.0.0 saves
	if not bundle:contains(UpgradedSetTracker.SET_IDS_ENCHANTS) then
		self.appliedEnchants = Class.make(J.HashMap)
	else
		IDs = bundle:getBoxedLongArray(UpgradedSetTracker.SET_IDS_ENCHANTS)
		local enchants = bundle:getClassArray(UpgradedSetTracker.SET_ENCHANTS)
		self.appliedEnchants:clear()
		for i = 0, IDs.length - 1 do
			self.appliedEnchants:put(setIdOf(Long.unbox(IDs[i])), enchants[i])
		end
	end
end

return MissileWeapon
