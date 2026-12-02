-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/melee/MeleeWeapon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- min(lvl), max(lvl) and STRReq(lvl) take a nil level as the original's min(), max() and STRReq()
-- do (KindOfWeapon, Weapon). Charger implements ActionIndicator.Action, as MonkEnergy does.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Weapon = J.Weapon
local MeleeWeapon = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MeleeWeapon", Weapon)

MeleeWeapon.AC_ABILITY = "ABILITY"

function MeleeWeapon:init()
	Weapon.init(self)
	self.tier = 0
end

function MeleeWeapon:activate(ch: any)
	Weapon.activate(self, ch)
	if Class.isA(ch, J.Hero) and ch.heroClass == J.HeroClass.DUELIST then
		J.Buff.affect(ch, MeleeWeapon.Charger)
	end
end

function MeleeWeapon:defaultAction(): string?
	local Dungeon = J.Dungeon
	if
		Dungeon.hero ~= nil
		and (Dungeon.hero.heroClass == J.HeroClass.DUELIST or Dungeon.hero:hasTalent(J.Talent.SWIFT_EQUIP))
	then
		return MeleeWeapon.AC_ABILITY
	else
		return Weapon.defaultAction(self)
	end
end

function MeleeWeapon:actions(hero: any): any
	local actions = Weapon.actions(self, hero)
	if self:isEquipped(hero) and hero.heroClass == J.HeroClass.DUELIST then
		actions:add(MeleeWeapon.AC_ABILITY)
	end
	return actions
end

function MeleeWeapon:actionName(action: string, hero: any): string
	if action == MeleeWeapon.AC_ABILITY then
		local Messages = J.Messages
		return Messages.upperCase(Messages.get(self, "ability_name"))
	else
		return Weapon.actionName(self, action, hero)
	end
end

function MeleeWeapon:execute(hero: any, action: string?)
	Weapon.execute(self, hero, action)

	if action == MeleeWeapon.AC_ABILITY then
		local HeroClass = J.HeroClass
		local Talent = J.Talent
		local GLog = J.GLog
		local Messages = J.Messages
		local Buff = J.Buff
		self.usesTargeting = false
		if not self:isEquipped(hero) then
			if hero:hasTalent(Talent.SWIFT_EQUIP) then
				if
					hero:buff(Talent.SwiftEquipCooldown) == nil
					or hero:buff(Talent.SwiftEquipCooldown):hasSecondUse()
				then
					self:execute(hero, J.EquipableItem.AC_EQUIP)
				elseif hero.heroClass == HeroClass.DUELIST then
					GLog.w(Messages.get(self, "ability_need_equip"))
				end
			elseif hero.heroClass == HeroClass.DUELIST then
				GLog.w(Messages.get(self, "ability_need_equip"))
			end
		-- selene: allow(empty_if)
		elseif hero.heroClass ~= HeroClass.DUELIST then
			--do nothing
		elseif self:STRReq() > hero:STR() then
			GLog.w(Messages.get(self, "ability_low_str"))
		elseif
			f32(Buff.affect(hero, MeleeWeapon.Charger).charges + Buff.affect(hero, MeleeWeapon.Charger).partialCharge)
			< self:abilityChargeUse(hero, nil)
		then
			GLog.w(Messages.get(self, "ability_no_charge"))
		else
			if self:targetingPrompt() == nil then
				self:duelistAbility(hero, hero.pos)
				J.Item.updateQuickslot()
			else
				self.usesTargeting = self:useTargeting()
				-- the anonymous CellSelector.Listener (docs/PORTING.md section 3)
				local listener = nil
				listener = Class.make(J.CellSelector.Listener)
				listener.onSelect = function(_this: any, cell: number?)
					if cell ~= nil then
						self:duelistAbility(hero, cell)
						J.Item.updateQuickslot()
					end
				end
				listener.prompt = function(_this: any): string?
					return self:targetingPrompt()
				end
				J.GameScene.selectCell(listener)
			end
		end
	end
end

--leave null for no targeting
function MeleeWeapon:targetingPrompt(): string?
	return nil
end

function MeleeWeapon:useTargeting(): boolean
	return self:targetingPrompt() ~= nil
end

function MeleeWeapon:targetingPos(_user: any, dst: number): number
	return dst --weapon abilities do not use projectile logic, no autoaim
end

function MeleeWeapon:duelistAbility(_hero: any, _target: number?)
	--do nothing by default
end

function MeleeWeapon:beforeAbilityUsed(hero: any, target: any)
	hero.belongings.abilityWeapon = self
	local Buff = J.Buff
	local charger = Buff.affect(hero, MeleeWeapon.Charger)

	charger.partialCharge = f32(charger.partialCharge - self:abilityChargeUse(hero, target))
	while charger.partialCharge < 0 and charger.charges > 0 do
		charger.charges -= 1
		charger.partialCharge = f32(charger.partialCharge + 1)
	end

	local Talent = J.Talent
	if
		hero.heroClass == J.HeroClass.DUELIST
		and hero:hasTalent(Talent.AGGRESSIVE_BARRIER)
		and f32(hero.HP / hero.HT) <= f32(0.5)
	then
		local shieldAmt = 1 + 2 * hero:pointsInTalent(Talent.AGGRESSIVE_BARRIER)
		Buff.affect(hero, J.Barrier):setShield(shieldAmt)
		hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, string.format("%d", shieldAmt), J.FloatingText.SHIELDING)
	end

	J.Item.updateQuickslot()
end

function MeleeWeapon:afterAbilityUsed(hero: any)
	hero.belongings.abilityWeapon = nil
	local Talent = J.Talent
	local Buff = J.Buff
	if hero:hasTalent(Talent.PRECISE_ASSAULT) then
		Buff.prolong(hero, Talent.PreciseAssaultTracker, f32(hero:cooldown() + 4))
	end
	if hero:hasTalent(Talent.VARIED_CHARGE) then
		local tracker = hero:buff(Talent.VariedChargeTracker)
		if tracker == nil or tracker.weapon == Class.of(self) or tracker.weapon == nil then
			Buff.affect(hero, Talent.VariedChargeTracker).weapon = Class.of(self)
		else
			tracker:detach()
			local charger = Buff.affect(hero, MeleeWeapon.Charger)
			charger:gainCharge(f32(hero:pointsInTalent(Talent.VARIED_CHARGE) / 6))
			J.ScrollOfRecharging.charge(hero)
		end
	end
	if hero:hasTalent(Talent.COMBINED_LETHALITY) then
		local tracker = hero:buff(Talent.CombinedLethalityAbilityTracker)
		if tracker == nil or tracker.weapon == self or tracker.weapon == nil then
			Buff.affect(hero, Talent.CombinedLethalityAbilityTracker, hero:cooldown()).weapon = self
		else
			--we triggered the talent, so remove the tracker
			tracker:detach()
		end
	end
	if hero:hasTalent(Talent.COMBINED_ENERGY) then
		local tracker = hero:buff(Talent.CombinedEnergyAbilityTracker)
		if tracker == nil or not tracker.monkAbilused then
			Buff.prolong(hero, Talent.CombinedEnergyAbilityTracker, 5).wepAbilUsed = true
		else
			tracker.wepAbilUsed = true
			Buff.affect(hero, J.MonkEnergy):processCombinedEnergy(tracker)
		end
	end
	if hero:buff(Talent.CounterAbilityTacker) ~= nil then
		local charger = Buff.affect(hero, MeleeWeapon.Charger)
		charger:gainCharge(f32(hero:pointsInTalent(Talent.COUNTER_ABILITY) * f32(0.375)))
		hero:buff(Talent.CounterAbilityTacker):detach()
	end
end

function MeleeWeapon.onAbilityKill(hero: any, killed: any)
	local Talent = J.Talent
	if killed.alignment == J.Char.Alignment.ENEMY and hero:hasTalent(Talent.LETHAL_HASTE) then
		--effectively 3/5 turns of greater haste
		J.Buff.affect(hero, J.GreaterHaste):set(2 + 2 * hero:pointsInTalent(Talent.LETHAL_HASTE))
	end
end

function MeleeWeapon:baseChargeUse(_hero: any, _target: any): number
	return 1 --abilities use 1 charge by default
end

function MeleeWeapon:abilityChargeUse(hero: any, target: any): number
	return self:baseChargeUse(hero, target)
end

-- min() and min(lvl)
function MeleeWeapon:min(lvl: number?): number
	if lvl == nil then
		return Weapon.min(self)
	end
	return self.tier --base
		+ lvl --level scaling
end

-- max() and max(lvl)
function MeleeWeapon:max(lvl: number?): number
	if lvl == nil then
		return Weapon.max(self)
	end
	return 5 * (self.tier + 1) --base
		+ lvl * (self.tier + 1) --level scaling
end

-- STRReq() and STRReq(lvl)
function MeleeWeapon:STRReq(lvl: number?): number
	if lvl == nil then
		return Weapon.STRReq(self)
	end
	local req = Weapon.STRReq_(self.tier, lvl)
	if self.masteryPotionBonus then
		req -= 2
	end
	return req
end

local evaluatingTwinUpgrades = false
function MeleeWeapon:buffedLvl(): number
	local Dungeon = J.Dungeon
	if
		not evaluatingTwinUpgrades
		and Dungeon.hero ~= nil
		and self:isEquipped(Dungeon.hero)
		and Dungeon.hero:hasTalent(J.Talent.TWIN_UPGRADES)
	then
		local other = nil
		if Dungeon.hero.belongings:weapon() ~= self then
			other = Dungeon.hero.belongings:weapon()
		end
		if Dungeon.hero.belongings:secondWep() ~= self then
			other = Dungeon.hero.belongings:secondWep()
		end

		if Class.isA(other, MeleeWeapon) then
			evaluatingTwinUpgrades = true
			local otherLevel = other:buffedLvl()
			evaluatingTwinUpgrades = false

			--weaker weapon needs to be 2/1/0 tiers lower, based on talent level
			if
				(self.tier + (3 - Dungeon.hero:pointsInTalent(J.Talent.TWIN_UPGRADES))) <= other.tier
				and otherLevel > Weapon.buffedLvl(self)
			then
				return otherLevel
			end
		end
	end
	return Weapon.buffedLvl(self)
end

function MeleeWeapon:damageRoll(owner: any): number
	local damage = self.augment:damageFactor(Weapon.damageRoll(self, owner))

	if Class.isA(owner, J.Hero) then
		local exStr = owner:STR() - self:STRReq()
		if exStr > 0 then
			damage += J.Hero.heroDamageIntRange(0, exStr)
		end
	end
	return damage
end

function MeleeWeapon:info(): string
	local info = Weapon.info(self)

	local Messages = J.Messages
	local Dungeon = J.Dungeon
	if self.levelKnown then
		info ..= "\n\n" .. Messages.get(
			MeleeWeapon,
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
			MeleeWeapon,
			"stats_unknown",
			self.tier,
			self:min(0),
			self:max(0),
			self:STRReq(0)
		)
		if Dungeon.hero ~= nil and self:STRReq(0) > Dungeon.hero:STR() then
			info ..= " " .. Messages.get(MeleeWeapon, "probably_too_heavy")
		end
	end

	local statsInfo = self:statsInfo()
	if statsInfo ~= "" then
		info ..= "\n\n" .. statsInfo
	end

	local Augment = Weapon.Augment
	if self.augment == Augment.SPEED then
		info ..= " " .. Messages.get(Weapon, "faster")
	elseif self.augment == Augment.DAMAGE then
		info ..= " " .. Messages.get(Weapon, "stronger")
	end

	local HolyWepBuff = J.HolyWeapon.HolyWepBuff
	if
		self:isEquipped(Dungeon.hero)
		and not self:hasCurseEnchant()
		and Dungeon.hero:buff(HolyWepBuff) ~= nil
		and (Dungeon.hero.subClass ~= J.HeroSubClass.PALADIN or self.enchantment == nil)
	then
		local HolyWeapon = J.HolyWeapon
		info ..= "\n\n" .. Messages.capitalize(
			Messages.get(
				Weapon,
				"enchanted",
				Messages.get(HolyWeapon, "ench_name", Messages.get(Weapon.Enchantment, "enchant"))
			)
		)
		info ..= " " .. Messages.get(HolyWeapon, "ench_desc")
	elseif self.enchantment ~= nil and (self.cursedKnown or not self.enchantment:curse()) then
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
		if self.enchantment ~= nil and self.enchantment:curse() then
			info ..= "\n\n" .. Messages.get(Weapon, "weak_cursed")
		else
			info ..= "\n\n" .. Messages.get(Weapon, "not_cursed")
		end
	end

	--the mage's staff has no ability as it can only be gained by the mage
	if Dungeon.hero ~= nil and Dungeon.hero.heroClass == J.HeroClass.DUELIST and not Class.isA(self, J.MagesStaff) then
		info ..= "\n\n" .. self:abilityInfo()
	end

	return info
end

function MeleeWeapon:statsInfo(): string
	return J.Messages.get(self, "stats_desc")
end

function MeleeWeapon:abilityInfo(): string
	return J.Messages.get(self, "ability_desc")
end

function MeleeWeapon:upgradeAbilityStat(_level: number): string?
	return nil
end

function MeleeWeapon:status(): string?
	local Dungeon = J.Dungeon
	if self:isEquipped(Dungeon.hero) and Dungeon.hero:buff(MeleeWeapon.Charger) ~= nil then
		local buff = Dungeon.hero:buff(MeleeWeapon.Charger)
		return string.format("%d", buff.charges) .. "/" .. string.format("%d", buff:chargeCap())
	else
		return Weapon.status(self)
	end
end

function MeleeWeapon:value(): number
	local price = 20 * self.tier
	if self:hasGoodEnchant() then
		price = Jm.toInt(f32(price * f32(1.5)))
		if Class.isA(self.enchantment, J.Crystal) then
			price *= 3
		end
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

-- ---------- Charger ----------

local Buff = J.Buff
local Charger = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.melee.MeleeWeapon$Charger", Buff)
Class.implements(Charger, J.ActionIndicator.Action)
MeleeWeapon.Charger = Charger

function Charger:init()
	Buff.init(self)
	--so that duelist keeps weapon charge on ankh revive
	self.revivePersists = true

	self.charges = 2
	self.partialCharge = 0
end

function Charger:act(): boolean
	local Dungeon = J.Dungeon
	local HeroSubClass = J.HeroSubClass
	if self.charges < self:chargeCap() then
		if J.Regeneration.regenOn() then
			--60 to 45 turns per charge
			local chargeToGain = f32(1 / f32(60 - f32(f32(1.5) * (self:chargeCap() - self.charges))))

			--40 to 30 turns per charge for champion
			if Dungeon.hero.subClass == HeroSubClass.CHAMPION then
				chargeToGain = f32(chargeToGain * f32(1.5))
			end

			--50% slower charge gain with brawler's stance enabled, even if buff is inactive
			if Dungeon.hero:buff(J.RingOfForce.BrawlersStance) ~= nil then
				chargeToGain = f32(chargeToGain * f32(0.50))
			end

			self.partialCharge = f32(self.partialCharge + chargeToGain)
		end

		local points = self.target:pointsInTalent(J.Talent.WEAPON_RECHARGING)
		if points > 0 and self.target:buff(J.Recharging) ~= nil or self.target:buff(J.ArtifactRecharge) ~= nil then
			--1 every 15 turns at +1, 10 turns at +2
			self.partialCharge = f32(self.partialCharge + f32(1 / f32(20 - f32(5 * points))))
		end

		if self.partialCharge >= 1 then
			self.charges += 1
			self.partialCharge = f32(self.partialCharge - 1)
			J.Item.updateQuickslot()
		end
	else
		self.partialCharge = 0
	end

	local ActionIndicator = J.ActionIndicator
	if ActionIndicator.action ~= self and Dungeon.hero.subClass == HeroSubClass.CHAMPION then
		ActionIndicator.setAction(self)
	end

	self:spend(J.Actor.TICK)
	return true
end

function Charger:fx(on: boolean)
	if on and J.Dungeon.hero.subClass == J.HeroSubClass.CHAMPION then
		J.ActionIndicator.setAction(self)
	end
end

function Charger:detach()
	Buff.detach(self)
	J.ActionIndicator.clearAction(self)
end

function Charger:chargeCap(): number
	local hero = J.Dungeon.hero
	--caps at level 19 with 8 or 10 charges
	if hero.subClass == J.HeroSubClass.CHAMPION then
		return math.min(10, 4 + Jm.idiv(hero.lvl - 1, 3))
	else
		return math.min(8, 2 + Jm.idiv(hero.lvl - 1, 3))
	end
end

function Charger:gainCharge(charge: number)
	if self.charges < self:chargeCap() then
		self.partialCharge = f32(self.partialCharge + charge)
		while self.partialCharge >= 1 do
			self.charges += 1
			self.partialCharge = f32(self.partialCharge - 1)
		end
		if self.charges >= self:chargeCap() then
			self.partialCharge = 0
			self.charges = self:chargeCap()
		end
		J.Item.updateQuickslot()
	end
end

Charger.CHARGES = "charges"
local PARTIALCHARGE = "partialCharge"

function Charger:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(Charger.CHARGES, self.charges)
	bundle:put(PARTIALCHARGE, self.partialCharge)
end

function Charger:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.charges = bundle:getInt(Charger.CHARGES)
	self.partialCharge = bundle:getFloat(PARTIALCHARGE)
end

function Charger:actionName(): string
	return J.Messages.get(MeleeWeapon, "swap")
end

function Charger:actionIcon(): number
	return J.HeroIcon.WEAPON_SWAP
end

function Charger:primaryVisual(): any
	local ico
	local Dungeon = J.Dungeon
	if Dungeon.hero.belongings._weapon == nil then
		ico = Class.make(J.HeroIcon, self)
	else
		ico = Class.make(J.ItemSprite, Dungeon.hero.belongings._weapon)
	end
	ico._width += 4 --shift slightly to the left to separate from smaller icon
	return ico
end

function Charger:secondaryVisual(): any
	local ico
	local Dungeon = J.Dungeon
	if Dungeon.hero.belongings._secondWep == nil then
		ico = Class.make(J.HeroIcon, self)
	else
		ico = Class.make(J.ItemSprite, Dungeon.hero.belongings._secondWep)
	end
	ico.scale:set(J.PixelScene.align(f32(0.51)))
	ico:brightness(f32(0.6))
	return ico
end

function Charger:indicatorColor(): number
	return 0x5500BB
end

function Charger:doAction()
	local Dungeon = J.Dungeon
	if Dungeon.hero.subClass ~= J.HeroSubClass.CHAMPION then
		return
	end

	local belongings = Dungeon.hero.belongings
	if belongings._secondWep == nil and belongings.backpack.items:size() >= belongings.backpack:capacity() then
		J.GLog.w(J.Messages.get(MeleeWeapon, "swap_full"))
		return
	end

	local temp = belongings._weapon
	belongings._weapon = belongings._secondWep
	belongings._secondWep = temp

	Dungeon.hero.sprite:operate(Dungeon.hero.pos)
	J.Sample.INSTANCE:play(J.Assets.Sounds.UNLOCK)

	J.ActionIndicator.setAction(self)
	J.Item.updateQuickslot()
	J.AttackIndicator.updateState()
end

return MeleeWeapon
