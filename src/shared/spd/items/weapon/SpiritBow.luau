-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/SpiritBow.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- SpiritArrow is a non-static inner class: SpiritBow.SpiritArrow, marked Class.inner, made with
-- its bow first (Java's SpiritBow.this, kept as `bow`). The private field `shooter`, an anonymous
-- CellSelector.Listener, is made per bow as the original's field initializer makes it; the
-- anonymous Actors of proc and of the flurry are Actors with act assigned on the instance.
-- min(lvl), max(lvl), STRReq(lvl) and level() take their overloads as Weapon's do.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Weapon = J.Weapon
local SpiritBow = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.SpiritBow", Weapon)

SpiritBow.AC_SHOOT = "SHOOT"

local newShooter

function SpiritBow:init()
	Weapon.init(self)
	self._image = J.ItemSpriteSheet.SPIRIT_BOW

	self._defaultAction = SpiritBow.AC_SHOOT
	self.usesTargeting = true

	self.unique = true
	self.bones = false

	self.sniperSpecial = false
	self.sniperSpecialBonusDamage = 0

	self.targetPos = 0

	self.shooter = newShooter(self)
end

function SpiritBow:actions(hero: any): any
	local actions = Weapon.actions(self, hero)
	actions:remove(J.EquipableItem.AC_EQUIP)
	actions:add(SpiritBow.AC_SHOOT)
	return actions
end

function SpiritBow:execute(hero: any, action: string?)
	Weapon.execute(self, hero, action)

	if action == SpiritBow.AC_SHOOT then
		local Item = J.Item
		Item.curUser = hero
		Item.curItem = self
		J.GameScene.selectCell(self.shooter)
	end
end

local harmfulPlants: any = nil
local function getHarmfulPlants(): any
	if harmfulPlants == nil then
		harmfulPlants = J.JArray.of(J.Blindweed, J.Firebloom, J.Icecap, J.Sorrowmoss, J.Stormvine)
	end
	return harmfulPlants
end

function SpiritBow:proc(attacker: any, defender: any, damage: number): number
	local Actor = J.Actor
	if attacker:buff(J.NaturesPower.naturesPowerTracker) ~= nil and not self.sniperSpecial then
		local a = Class.make(Actor)
		a._actPriority = Actor.VFX_PRIO
		a.act = function(this: any): boolean
			local Talent = J.Talent
			local Random = J.Random
			if Random.Int(12) < attacker:pointsInTalent(Talent.NATURES_WRATH) then
				local plant = J.Reflection.newInstance(Random.element(getHarmfulPlants()))
				plant.pos = defender.pos
				plant:activate(if defender:isAlive() then defender else nil)
			end

			if not defender:isAlive() then
				local tracker = attacker:buff(J.NaturesPower.naturesPowerTracker)
				if tracker ~= nil then
					tracker:extend(attacker:pointsInTalent(Talent.WILD_MOMENTUM))
				end
			end

			Actor.remove(this)
			return true
		end
		Actor.add(a)
	end

	return Weapon.proc(self, attacker, defender, damage)
end

function SpiritBow:info(): string
	local Messages = J.Messages
	local Dungeon = J.Dungeon
	local info = Weapon.info(self)

	info ..= "\n\n" .. Messages.get(
		SpiritBow,
		"stats",
		Jm.round(self.augment:damageFactor(self:min())),
		Jm.round(self.augment:damageFactor(self:max())),
		self:STRReq()
	)

	if self:STRReq() > Dungeon.hero:STR() then
		info ..= " " .. Messages.get(Weapon, "too_heavy")
	elseif Dungeon.hero:STR() > self:STRReq() then
		info ..= " " .. Messages.get(Weapon, "excess_str", Dungeon.hero:STR() - self:STRReq())
	end

	local Augment = Weapon.Augment
	if self.augment == Augment.SPEED then
		info ..= "\n\n" .. Messages.get(Weapon, "faster")
	elseif self.augment == Augment.DAMAGE then
		info ..= "\n\n" .. Messages.get(Weapon, "stronger")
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

	if self.cursed and self:isEquipped(Dungeon.hero) then
		info ..= "\n\n" .. Messages.get(Weapon, "cursed_worn")
	elseif self.cursedKnown and self.cursed then
		info ..= "\n\n" .. Messages.get(Weapon, "cursed")
	elseif not self:isIdentified() and self.cursedKnown then
		info ..= "\n\n" .. Messages.get(Weapon, "not_cursed")
	end

	info ..= "\n\n" .. Messages.get(J.MissileWeapon, "distance")

	return info
end

-- STRReq() and STRReq(lvl)
function SpiritBow:STRReq(lvl: number?): number
	if lvl == nil then
		return self:STRReq(self:level())
	end
	return Weapon.STRReq_(1, lvl) --tier 1
end

local function sharpshootingBonus(hero: any): number
	return J.RingOfSharpshooting.levelDamageBonus(hero)
end

-- min() and min(lvl): the level is not used
function SpiritBow:min(_lvl: number?): number
	local hero = J.Dungeon.hero
	local dmg = 1
		+ hero.lvl // 5
		+ sharpshootingBonus(hero)
		+ (if self.curseInfusionBonus then 1 + hero.lvl // 30 else 0)
	return math.max(0, dmg)
end

-- max() and max(lvl): the level is not used
function SpiritBow:max(_lvl: number?): number
	local hero = J.Dungeon.hero
	local dmg = 6
		+ Jm.toInt(f32(hero.lvl / f32(2.5)))
		+ 2 * sharpshootingBonus(hero)
		+ (if self.curseInfusionBonus then 2 + hero.lvl // 15 else 0)
	return math.max(0, dmg)
end

function SpiritBow:targetingPos(user: any, dst: number): number
	return self:knockArrow():targetingPos(user, dst)
end

function SpiritBow:damageRoll(owner: any): number
	local damage = self.augment:damageFactor(Weapon.damageRoll(self, owner))

	if Class.isA(owner, J.Hero) then
		local exStr = owner:STR() - self:STRReq()
		if exStr > 0 then
			damage += J.Hero.heroDamageIntRange(0, exStr)
		end
	end

	if self.sniperSpecial then
		damage = Jm.round(f32(damage * f32(1 + self.sniperSpecialBonusDamage)))

		local Augment = Weapon.Augment
		if self.augment == Augment.NONE then
			damage = Jm.round(f32(damage * f32(0.667)))
		elseif self.augment == Augment.SPEED then
			damage = Jm.round(f32(damage * f32(0.5)))
		elseif self.augment == Augment.DAMAGE then
			--as distance increases so does damage, capping at 3x:
			--1.20x|1.35x|1.52x|1.71x|1.92x|2.16x|2.43x|2.74x|3.00x
			local distance = J.Dungeon.level:distance(owner.pos, self.targetPos) - 1
			local multiplier = math.min(3, f32(f32(1.2) * f32(math.pow(1.125, distance))))
			damage = Jm.round(f32(damage * multiplier))
		end
	end

	return damage
end

function SpiritBow:baseDelay(owner: any): number
	if self.sniperSpecial then
		local Augment = Weapon.Augment
		if self.augment == Augment.SPEED then
			return 1
		elseif self.augment == Augment.DAMAGE then
			return 2
		else
			return 0
		end
	else
		return Weapon.baseDelay(self, owner)
	end
end

function SpiritBow:speedMultiplier(owner: any): number
	local speed = Weapon.speedMultiplier(self, owner)
	if owner:buff(J.NaturesPower.naturesPowerTracker) ~= nil then
		-- +33% speed to +50% speed, depending on talent points
		speed = f32(speed + f32((8 + owner:pointsInTalent(J.Talent.GROWING_POWER)) / 24))
	end
	return speed
end

-- level() reads; level(value) sets the item's level as Item's does
function SpiritBow:level(value: number?): any
	if value ~= nil then
		return Weapon.level(self, value)
	end
	local hero = J.Dungeon.hero
	local level = if hero == nil then 0 else hero.lvl // 5
	if self.curseInfusionBonus then
		level += 1 + level // 6
	end
	return level
end

--level isn't affected by buffs/debuffs
function SpiritBow:buffedLvl(): number
	return self:level()
end

function SpiritBow:isUpgradable(): boolean
	return false
end

function SpiritBow:knockArrow(): any
	return Class.make(SpiritBow.SpiritArrow, self)
end

function newShooter(bow: any): any
	local s = Class.make(J.CellSelector.Listener)
	s.onSelect = function(_s: any, target: number?)
		if target ~= nil then
			bow:knockArrow():cast(J.Item.curUser, target)
		end
	end
	s.prompt = function(_s: any): string
		return J.Messages.get(SpiritBow, "prompt")
	end
	return s
end

-- ---------- SpiritArrow ----------

local MissileWeapon = J.MissileWeapon
local SpiritArrow =
	Class.inner(Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.SpiritBow$SpiritArrow", MissileWeapon))
SpiritBow.SpiritArrow = SpiritArrow

function SpiritArrow:init(bow: any)
	-- SpiritBow.this, set before the superclass constructor runs, as Java's outer reference is
	self.bow = bow
	MissileWeapon.init(self)
	self._image = J.ItemSpriteSheet.SPIRIT_ARROW

	self._hitSound = J.Assets.Sounds.HIT_ARROW

	self.setID = MissileWeapon.setIdOf(0, 0)

	self.flurryCount = -1
	self.flurryActor = nil
end

function SpiritArrow:actions(_hero: any): any
	return Class.make(J.ArrayList)
end

function SpiritArrow:defaultAction(): string?
	return nil
end

function SpiritArrow:defaultQuantity(): number
	return 1
end

function SpiritArrow:emitter(): any
	if J.Dungeon.hero:buff(J.NaturesPower.naturesPowerTracker) ~= nil and not self.bow.sniperSpecial then
		local e = Class.make(J.Emitter)
		e:pos(5, 5)
		e.fillTarget = false
		e:pour(J.LeafParticle.GENERAL, f32(0.01))
		return e
	else
		return MissileWeapon.emitter(self)
	end
end

function SpiritArrow:damageRoll(owner: any): number
	return self.bow:damageRoll(owner)
end

function SpiritArrow:hasEnchant(type_: any, owner: any): boolean
	return self.bow:hasEnchant(type_, owner)
end

function SpiritArrow:proc(attacker: any, defender: any, damage: number): number
	return self.bow:proc(attacker, defender, damage)
end

function SpiritArrow:delayFactor(user: any): number
	return self.bow:delayFactor(user)
end

function SpiritArrow:accuracyFactor(owner: any, target: any): number
	if self.bow.sniperSpecial and self.bow.augment == Weapon.Augment.DAMAGE then
		return math.huge
	else
		return MissileWeapon.accuracyFactor(self, owner, target)
	end
end

-- STRReq() and STRReq(lvl): the bow's, whatever the level
function SpiritArrow:STRReq(_lvl: number?): number
	return self.bow:STRReq()
end

function SpiritArrow:onThrow(cell: number)
	local curUser = J.Item.curUser
	local enemy = J.Actor.findChar(cell)
	if enemy == nil or enemy == curUser then
		self.parent = nil
		J.Splash.at(cell, 0xCC99FFFF, 1)
	else
		if not curUser:shoot(enemy, self) then
			J.Splash.at(cell, 0xCC99FFFF, 1)
		end
		if self.bow.sniperSpecial and self.bow.augment ~= Weapon.Augment.SPEED then
			self.bow.sniperSpecial = false
		end
	end
end

function SpiritArrow:split(_amount: number): any
	return nil
end

function SpiritArrow:throwSound()
	J.Sample.INSTANCE:play(J.Assets.Sounds.ATK_SPIRITBOW, 1, J.Random.Float(f32(0.87), f32(1.15)))
end

-- user.buff(LethalMomentumTracker): detached and next(), else spendAndNext(castDelay)
local function endTurn(arrow: any, user: any, cell: number)
	local Talent = J.Talent
	if user:buff(Talent.LethalMomentumTracker) ~= nil then
		user:buff(Talent.LethalMomentumTracker):detach()
		user:next()
	else
		user:spendAndNext(arrow:castDelay(user, cell))
	end
end

function SpiritArrow:cast(user: any, dst: number)
	local Actor = J.Actor
	local Item = J.Item
	local Talent = J.Talent
	local bow = self.bow
	local cell = self:throwPos(user, dst)
	bow.targetPos = cell
	if bow.sniperSpecial and bow.augment == Weapon.Augment.SPEED then
		if self.flurryCount == -1 then
			self.flurryCount = 3
		end

		local enemy = Actor.findChar(cell)

		if enemy == nil then
			endTurn(self, user, cell)
			bow.sniperSpecial = false
			self.flurryCount = -1

			if self.flurryActor ~= nil then
				self.flurryActor:next()
				self.flurryActor = nil
			end
			return
		end

		local QuickSlotButton = J.QuickSlotButton
		QuickSlotButton.target(enemy)

		user:busy()

		self:throwSound()

		user.sprite:zap(cell)
		user.sprite.parent:recycle(J.MissileSprite):reset(user.sprite, cell, self, function()
			if enemy:isAlive() then
				Item.curUser = user
				self:onThrow(cell)
			end

			self.flurryCount -= 1
			if self.flurryCount > 0 then
				local a = Class.make(Actor)
				a._actPriority = Actor.VFX_PRIO - 1
				a.act = function(this: any): boolean
					self.flurryActor = this
					local target = QuickSlotButton.autoAim(enemy, self)
					if target == -1 then
						target = cell
					end
					self:cast(user, target)
					Actor.remove(this)
					return false
				end
				Actor.add(a)
				Item.curUser:next()
			else
				endTurn(self, user, cell)
				bow.sniperSpecial = false
				self.flurryCount = -1
			end

			if self.flurryActor ~= nil then
				self.flurryActor:next()
				self.flurryActor = nil
			end
		end)
	else
		if user:hasTalent(Talent.SEER_SHOT) and user:buff(Talent.SeerShotCooldown) == nil then
			local shotPos = self:throwPos(user, dst)
			if Actor.findChar(shotPos) == nil then
				local Buff = J.Buff
				local Dungeon = J.Dungeon
				local a = Buff.affect(user, J.RevealedArea, 5 * user:pointsInTalent(Talent.SEER_SHOT))
				a.depth = Dungeon.depth
				a.branch = Dungeon.branch
				a.pos = shotPos
				Buff.affect(user, Talent.SeerShotCooldown, 20)
			end
		end

		MissileWeapon.cast(self, user, dst)
	end
end

return SpiritBow
