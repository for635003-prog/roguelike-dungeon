-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/MagesStaff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The constructors MagesStaff() and MagesStaff(Wand) are one init with an optional wand.
-- gainCharge(amt) and gainCharge(amt, overcharge) are one method (overcharge defaults to false).
-- The Emitter.Factory is a table with emit and lightMode; StaffParticle, a non-static inner class,
-- is made per staff and marked with Class.inner (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local MeleeWeapon = J.MeleeWeapon
local MagesStaff = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MagesStaff", MeleeWeapon)

MagesStaff.AC_IMBUE = "IMBUE"
MagesStaff.AC_ZAP = "ZAP"

local STAFF_SCALE_FACTOR = f32(0.75)

local newItemSelector, newParticleFactory

-- MagesStaff(), and MagesStaff(Wand wand)
function MagesStaff:init(wand: any?)
	MeleeWeapon.init(self)
	self.itemSelector = newItemSelector(self)
	self.StaffParticleFactory = newParticleFactory(self)

	self._image = J.ItemSpriteSheet.MAGES_STAFF or 0
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = f32(1.1)

	self.tier = 1

	self._defaultAction = MagesStaff.AC_ZAP
	self.usesTargeting = true

	self.unique = true
	self.bones = false

	self.wand = nil

	if wand ~= nil then
		wand:identify()
		wand.cursed = false
		self.wand = wand
		self:updateWand(false)
		wand.curCharges = wand.maxCharges
	end
end

function MagesStaff:max(lvl: number?): number
	if lvl == nil then
		return MeleeWeapon.max(self)
	end
	return Jm.round(f32(3 * (self.tier + 1))) --6 base damage, down from 10
		+ lvl * (self.tier + 1) --scaling unaffected
end

function MagesStaff:actions(hero: any): any
	local actions = MeleeWeapon.actions(self, hero)
	actions:add(MagesStaff.AC_IMBUE)
	if self.wand ~= nil and self.wand.curCharges > 0 then
		actions:add(MagesStaff.AC_ZAP)
	end
	return actions
end

function MagesStaff:defaultAction(): string?
	return MagesStaff.AC_ZAP
end

function MagesStaff:activate(ch: any)
	MeleeWeapon.activate(self, ch)
	self:applyWandChargeBuff(ch)
end

function MagesStaff:targetingPos(user: any, dst: number): number
	if self.wand ~= nil then
		return self.wand:targetingPos(user, dst)
	else
		return MeleeWeapon.targetingPos(self, user, dst)
	end
end

function MagesStaff:execute(hero: any, action: string?)
	MeleeWeapon.execute(self, hero, action)

	if action == MagesStaff.AC_IMBUE then
		J.Item.curUser = hero
		J.GameScene.selectItem(self.itemSelector)
	elseif action == MagesStaff.AC_ZAP then
		if self.wand == nil then
			J.GameScene.show(Class.make(J.WndUseItem, nil, self))
			return
		end

		if self.cursed or self:hasCurseEnchant() then
			self.wand.cursed = true
		else
			self.wand.cursed = false
		end
		self.wand:execute(hero, MagesStaff.AC_ZAP)
	end
end

function MagesStaff:buffedVisiblyUpgraded(): number
	if self.wand ~= nil then
		return math.max(MeleeWeapon.buffedVisiblyUpgraded(self), self.wand:buffedVisiblyUpgraded())
	else
		return MeleeWeapon.buffedVisiblyUpgraded(self)
	end
end

function MagesStaff:proc(attacker: any, defender: any, damage: number): number
	local Hero = J.Hero
	local Talent = J.Talent
	local Dungeon = J.Dungeon
	if Class.isA(attacker, Hero) and attacker:hasTalent(Talent.MYSTICAL_CHARGE) then
		local hero = attacker
		J.ArtifactRecharge.chargeArtifacts(hero, f32(hero:pointsInTalent(Talent.MYSTICAL_CHARGE) / 2))
	end

	local empoweredStrike = attacker:buff(Talent.EmpoweredStrikeTracker)
	if empoweredStrike ~= nil then
		damage = Jm.round(f32(damage * f32(1 + f32(Dungeon.hero:pointsInTalent(Talent.EMPOWERED_STRIKE) / 6))))
	end

	if self.wand ~= nil and Class.isA(attacker, Hero) and attacker.subClass == J.HeroSubClass.BATTLEMAGE then
		if self.wand.curCharges < self.wand.maxCharges then
			self.wand.partialCharge = f32(self.wand.partialCharge + f32(0.5))
		end
		J.ScrollOfRecharging.charge(attacker)
		self.wand:onHit(self, attacker, defender, damage)
	end

	if empoweredStrike ~= nil then
		if not empoweredStrike.delayedDetach then
			empoweredStrike:detach()
		end
		if not Class.isA(defender, J.Mob) or not defender:surprisedBy(attacker) then
			J.Sample.INSTANCE:play(J.Assets.Sounds.HIT_STRONG, f32(0.75), f32(1.2))
		end
	end
	return MeleeWeapon.proc(self, attacker, defender, damage)
end

function MagesStaff:reachFactor(owner: any): number
	local reach = MeleeWeapon.reachFactor(self, owner)
	if
		Class.isA(owner, J.Hero)
		and Class.isA(self.wand, J.WandOfDisintegration)
		and owner.subClass == J.HeroSubClass.BATTLEMAGE
	then
		reach += Jm.round(J.Wand.procChanceMultiplier(owner))
	end
	return reach
end

function MagesStaff:collect(container: any?): boolean
	if container == nil then
		return J.Item.collect(self)
	end
	if MeleeWeapon.collect(self, container) then
		if container.owner ~= nil then
			self:applyWandChargeBuff(container.owner)
		end
		return true
	else
		return false
	end
end

function MagesStaff:onDetach()
	if self.wand ~= nil then
		self.wand:stopCharging()
	end
end

function MagesStaff:imbueWand(wand: any, owner: any): any
	local Dungeon = J.Dungeon
	local Talent = J.Talent
	local GLog = J.GLog
	local oldStaffcharges = if self.wand ~= nil then self.wand.curCharges else 0

	if owner == Dungeon.hero and self.wand ~= nil and Dungeon.hero:hasTalent(Talent.WAND_PRESERVATION) then
		local counter = J.Buff.affect(Dungeon.hero, Talent.WandPreservationCounter)
		if counter:count() == 0 then
			counter:countUp(1)
			self.wand:level(0)
			if not self.wand:collect() then
				Dungeon.level:drop(self.wand, owner.pos)
			end
			GLog.newLine()
			GLog.p(J.Messages.get(self, "preserved"))
		end
	end

	self.wand = nil

	wand.resinBonus = 0
	wand:updateLevel()

	--syncs the level of the two items.
	local targetLevel = math.max(self:trueLevel(), wand:trueLevel())

	--if the staff's level is being overridden by the wand, preserve 1 upgrade
	if wand:trueLevel() >= self:trueLevel() and self:trueLevel() > 0 then
		targetLevel += 1
	end

	self:level(targetLevel)
	self.wand = wand
	wand.curChargeKnown = true
	wand.levelKnown = true
	self:updateWand(false)
	wand.curCharges = math.min(wand.maxCharges, wand.curCharges + oldStaffcharges)
	if owner ~= nil then
		self:applyWandChargeBuff(owner)
	elseif Dungeon.hero.belongings:contains(self) then
		self:applyWandChargeBuff(Dungeon.hero)
	end

	if wand.cursed and (not self.cursed or not self:hasCurseEnchant()) then
		J.EquipableItem.equipCursed(Dungeon.hero)
		self.cursed = true
		self.cursedKnown = true
		self:enchant(J.Weapon.Enchantment.randomCurse())
	end

	--This is necessary to reset any particles.
	--FIXME this is gross, should implement a better way to fully reset quickslot visuals
	local slot = Dungeon.quickslot:getSlot(self)
	if slot ~= -1 then
		Dungeon.quickslot:clearSlot(slot)
		J.Item.updateQuickslot()
		Dungeon.quickslot:setSlot(slot, self)
		J.Item.updateQuickslot()
	end

	J.Badges.validateItemLevelAquired(self)

	return self
end

-- gainCharge(amt), and gainCharge(amt, overcharge)
function MagesStaff:gainCharge(amt: number, overcharge: boolean?)
	if self.wand ~= nil then
		self.wand:gainCharge(amt, overcharge == true)
	end
end

function MagesStaff:applyWandChargeBuff(owner: any)
	if self.wand ~= nil then
		self.wand:charge(owner, STAFF_SCALE_FACTOR)
	end
end

function MagesStaff:wandClass(): any
	return if self.wand ~= nil then Class.of(self.wand) else nil
end

-- upgrade(boolean enchant); upgrade() and upgrade(n) are Weapon's, which come back here
function MagesStaff:upgrade(enchant: any?): any
	if type(enchant) ~= "boolean" then
		return MeleeWeapon.upgrade(self, enchant)
	end
	MeleeWeapon.upgrade(self, enchant)

	self:updateWand(true)

	return self
end

-- degrade(); degrade(n) is Item's, which calls degrade() n times
function MagesStaff:degrade(n: number?): any
	if n ~= nil then
		return MeleeWeapon.degrade(self, n)
	end
	MeleeWeapon.degrade(self)

	self:updateWand(false)

	return self
end

function MagesStaff:updateWand(levelled: boolean)
	if self.wand ~= nil then
		local curCharges = self.wand.curCharges
		self.wand:level(self:level())
		--gives the wand one additional max charge
		self.wand.maxCharges = math.min(self.wand.maxCharges + 1, 10)
		self.wand.curCharges = math.min(curCharges + (if levelled then 1 else 0), self.wand.maxCharges)
		J.Item.updateQuickslot()
	end
end

function MagesStaff:status(): string?
	if self.wand == nil then
		return MeleeWeapon.status(self)
	else
		return self.wand:status()
	end
end

function MagesStaff:name(): string
	if self.wand == nil then
		return MeleeWeapon.name(self)
	else
		local name = J.Messages.get(self.wand, "staff_name")
		return if self.enchantment ~= nil and (self.cursedKnown or not self.enchantment:curse())
			then self.enchantment:name(name)
			else name
	end
end

function MagesStaff:info(): string
	local info = MeleeWeapon.info(self)

	if self.wand ~= nil then
		local Messages = J.Messages
		info ..= "\n\n" .. Messages.get(self, "has_wand", Messages.get(self.wand, "name"))
		if (not self.cursed and not self:hasCurseEnchant()) or not self.cursedKnown then
			info ..= " " .. self.wand:statsDesc()
		else
			info ..= " " .. Messages.get(self, "cursed_wand")
		end

		if J.Dungeon.hero.subClass == J.HeroSubClass.BATTLEMAGE then
			info ..= "\n\n" .. Messages.get(self.wand, "bmage_desc")
		end
	end

	return info
end

function MagesStaff:emitter(): any
	if self.wand == nil then
		return nil
	end
	local emitter = Class.make(J.Emitter)
	emitter:pos(f32(12.5), 3)
	emitter.fillTarget = false
	emitter:pour(self.StaffParticleFactory, f32(0.1))
	return emitter
end

local WAND = "wand"

function MagesStaff:storeInBundle(bundle: any)
	MeleeWeapon.storeInBundle(self, bundle)
	bundle:put(WAND, self.wand)
end

function MagesStaff:restoreFromBundle(bundle: any)
	MeleeWeapon.restoreFromBundle(self, bundle)
	self.wand = bundle:get(WAND)
	if self.wand ~= nil then
		self.wand.maxCharges = math.min(self.wand.maxCharges + 1, 10)
	end
end

function MagesStaff:value(): number
	return 0
end

-- enchant(ench); enchant() draws a random one and comes back here (Weapon)
function MagesStaff:enchant(...: any): any
	if select("#", ...) == 0 then
		return MeleeWeapon.enchant(self)
	end
	local ench = ...
	if self.curseInfusionBonus and (ench == nil or not ench:curse()) then
		self.curseInfusionBonus = false
		self:updateWand(false)
	end
	return MeleeWeapon.enchant(self, ench)
end

-- ---------- itemSelector (the anonymous WndBag.ItemSelector) ----------

local function applyWand(staff: any, wand: any)
	local Item = J.Item
	local curUser = Item.curUser
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	curUser.sprite:emitter():burst(J.ElmoParticle.FACTORY, 12)
	Item.evoke(curUser)

	J.Dungeon.quickslot:clearItem(wand)

	wand:detach(curUser.belongings.backpack)

	J.GLog.p(J.Messages.get(MagesStaff, "imbue", wand:name()))
	staff:imbueWand(wand, curUser)

	Item.updateQuickslot()
end

newItemSelector = function(staff: any): any
	local WndBag = J.WndBag
	local selector = Class.make(WndBag.ItemSelector)
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(MagesStaff, "prompt")
	end
	selector.preferredBag = function(_s: any): any
		return J.MagicalHolster
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return Class.isA(item, J.Wand)
	end
	selector.onSelect = function(_s: any, item: any)
		if item == nil then
			return
		end
		local Messages = J.Messages
		local Dungeon = J.Dungeon

		local newLevel
		local itemLevel = item:trueLevel()
		if itemLevel >= staff:trueLevel() then
			if staff:trueLevel() > 0 then
				newLevel = itemLevel + 1
			else
				newLevel = itemLevel
			end
		else
			newLevel = staff:trueLevel()
		end

		local bodyText = Messages.get(MagesStaff, "imbue_desc")
		if item:isIdentified() then
			bodyText ..= "\n\n" .. Messages.get(MagesStaff, "imbue_level", newLevel)
		else
			bodyText ..= "\n\n" .. Messages.get(MagesStaff, "imbue_unknown", staff:trueLevel())
		end

		if not item.cursedKnown or item.cursed then
			bodyText ..= "\n\n" .. Messages.get(MagesStaff, "imbue_cursed")
		end

		if staff.wand ~= nil then
			local Talent = J.Talent
			if
				Dungeon.hero:hasTalent(Talent.WAND_PRESERVATION)
				and Dungeon.hero:buff(Talent.WandPreservationCounter) == nil
			then
				bodyText ..= "\n\n" .. Messages.get(MagesStaff, "imbue_talent")
			else
				bodyText ..= "\n\n" .. Messages.get(MagesStaff, "imbue_lost")
			end
		end

		local wnd = Class.make(
			J.WndOptions,
			Class.make(J.ItemSprite, item),
			Messages.titleCase(item:name()),
			bodyText,
			Messages.get(MagesStaff, "yes"),
			Messages.get(MagesStaff, "no")
		)
		wnd.onSelect = function(_w: any, index: number)
			if index == 0 then
				applyWand(staff, item)
			end
		end
		J.GameScene.show(wnd)
	end
	return selector
end

-- ---------- StaffParticleFactory (the anonymous Emitter.Factory) ----------

newParticleFactory = function(staff: any): any
	local factory = Class.make(J.Emitter.Factory)
	--reimplementing this is needed as instance creation of new staff particles must be within this class.
	factory.emit = function(_f: any, emitter: any, _index: number, x: number, y: number)
		local c = emitter:getFirstAvailable(MagesStaff.StaffParticle)
		if c == nil then
			c = Class.make(MagesStaff.StaffParticle, staff)
			emitter:add(c)
		end
		c:reset(x, y)
	end
	--some particles need light mode, others don't
	factory.lightMode = function(_f: any): boolean
		local wand = staff.wand
		return not (
			Class.isA(wand, J.WandOfDisintegration)
			or Class.isA(wand, J.WandOfCorruption)
			or Class.isA(wand, J.WandOfCorrosion)
			or Class.isA(wand, J.WandOfRegrowth)
			or Class.isA(wand, J.WandOfLivingEarth)
		)
	end
	return factory
end

-- ---------- StaffParticle ----------

--determines particle effects to use based on wand the staff owns.
local PixelParticle = J.PixelParticle
local StaffParticle =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MagesStaff$StaffParticle", PixelParticle)
Class.inner(StaffParticle)
MagesStaff.StaffParticle = StaffParticle

-- the outer staff is the constructor's argument, as Java passes it to an inner class
function StaffParticle:init(staff: any)
	PixelParticle.init(self)
	self.staff = staff
	self.minSize = 0
	self.maxSize = 0
	self.sizeJitter = 0
end

function StaffParticle:reset(x: number, y: number)
	self:revive()

	self.speed:set(0)

	self.x = f32(x)
	self.y = f32(y)

	if self.staff.wand ~= nil then
		self.staff.wand:staffFx(self)
	end
end

function StaffParticle:setSize(minSize: number, maxSize: number)
	self.minSize = minSize
	self.maxSize = maxSize
end

function StaffParticle:setLifespan(life: number)
	self.lifespan = life
	self.left = life
end

function StaffParticle:shuffleXY(amt: number)
	local Random = J.Random
	self.x = f32(self.x + Random.Float(-amt, amt))
	self.y = f32(self.y + Random.Float(-amt, amt))
end

function StaffParticle:radiateXY(amt: number)
	local hypot = f32(math.sqrt(self.speed.x * self.speed.x + self.speed.y * self.speed.y))
	self.x = f32(self.x + f32(f32(self.speed.x / hypot) * amt))
	self.y = f32(self.y + f32(f32(self.speed.y / hypot) * amt))
end

function StaffParticle:update()
	PixelParticle.update(self)
	self:size(
		f32(
			f32(self.minSize + f32(f32(self.left / self.lifespan) * f32(self.maxSize - self.minSize)))
				+ J.Random.Float(self.sizeJitter)
		)
	)
end

return MagesStaff
