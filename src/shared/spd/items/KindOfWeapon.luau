-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/KindOfWeapon.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's field `hitSound` shares its name with the method hitSound(pitch), so the field is
-- `_hitSound`. min()/min(lvl) and max()/max(lvl) are one method each: with no level they take
-- buffedLvl(), as the original's min() and max() do; an override takes a nil level the same way.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local EquipableItem = J.EquipableItem
local KindOfWeapon = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.KindOfWeapon", EquipableItem)

function KindOfWeapon:init()
	EquipableItem.init(self)
	self._hitSound = J.Assets.Sounds.HIT
	self.hitSoundPitch = 1
end

function KindOfWeapon:execute(hero: any, action: string?)
	if action ~= nil and hero.subClass == J.HeroSubClass.CHAMPION and action == EquipableItem.AC_EQUIP then
		self.usesTargeting = false
		local Messages = J.Messages
		local primaryName = Messages.titleCase(
			if hero.belongings._weapon ~= nil
				then hero.belongings._weapon:trueName()
				else Messages.get(KindOfWeapon, "empty")
		)
		local secondaryName = Messages.titleCase(
			if hero.belongings._secondWep ~= nil
				then hero.belongings._secondWep:trueName()
				else Messages.get(KindOfWeapon, "empty")
		)
		-- (the English text is ASCII, so bytes are Java's chars)
		if #primaryName > 18 then
			primaryName = string.sub(primaryName, 1, 15) .. "..."
		end
		if #secondaryName > 18 then
			secondaryName = string.sub(secondaryName, 1, 15) .. "..."
		end
		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.ItemSprite, self),
			Messages.titleCase(self:name()),
			Messages.get(KindOfWeapon, "which_equip_msg"),
			Messages.get(KindOfWeapon, "which_equip_primary", primaryName),
			Messages.get(KindOfWeapon, "which_equip_secondary", secondaryName)
		)
		wnd.onSelect = function(this: any, index: number)
			WndOptions.onSelect(this, index)
			if index == 0 or index == 1 then
				--In addition to equipping itself, item reassigns itself to the quickslot
				--This is a special case as the item is being removed from inventory, but is staying with the hero.
				local quickslot = J.Dungeon.quickslot
				local slot = quickslot:getSlot(self)
				EquipableItem.slotOfUnequipped = -1
				if index == 0 then
					self:doEquip(hero)
				else
					self:equipSecondary(hero)
				end
				if slot ~= -1 then
					quickslot:setSlot(slot, self)
					J.Item.updateQuickslot()
				--if this item wasn't quickslotted, but the item it is replacing as equipped was
				--then also have the item occupy the unequipped item's quickslot
				elseif EquipableItem.slotOfUnequipped ~= -1 and self:defaultAction() ~= nil then
					quickslot:setSlot(EquipableItem.slotOfUnequipped, self)
					J.Item.updateQuickslot()
				end
			end
		end
		J.GameScene.show(wnd)
	else
		EquipableItem.execute(self, hero, action)
	end
end

function KindOfWeapon:isEquipped(hero: any): boolean
	return hero ~= nil and (hero.belongings:weapon() == self or hero.belongings:secondWep() == self)
end

local isSwiftEquipping = false

function KindOfWeapon:timeToEquip(hero: any): number
	return if isSwiftEquipping then 0 else EquipableItem.timeToEquip(self, hero)
end

function KindOfWeapon:doEquip(hero: any): boolean
	isSwiftEquipping = false
	local Talent = J.Talent
	if hero.belongings:contains(self) and hero:hasTalent(Talent.SWIFT_EQUIP) then
		if hero:buff(Talent.SwiftEquipCooldown) == nil or hero:buff(Talent.SwiftEquipCooldown):hasSecondUse() then
			isSwiftEquipping = true
		end
	end

	-- 15/25% chance
	if
		hero.heroClass ~= J.HeroClass.CLERIC
		and hero:hasTalent(Talent.HOLY_INTUITION)
		and self.cursed
		and not self.cursedKnown
		and J.Random.Int(20) < 1 + 2 * hero:pointsInTalent(Talent.HOLY_INTUITION)
	then
		self.cursedKnown = true
		J.GLog.p(J.Messages.get(self, "curse_detected"))
		return false
	end

	self:detachAll(hero.belongings.backpack)

	if hero.belongings._weapon == nil or hero.belongings._weapon:doUnequip(hero, true) then
		hero.belongings._weapon = self
		self:activate(hero)
		Talent.onItemEquipped(hero, self)
		J.Badges.validateDuelistUnlock()
		J.Item.updateQuickslot()

		self.cursedKnown = true
		if self.cursed then
			EquipableItem.equipCursed(hero)
			J.GLog.n(J.Messages.get(KindOfWeapon, "equip_cursed"))
		end

		hero:spendAndNext(self:timeToEquip(hero))
		if isSwiftEquipping then
			J.GLog.i(J.Messages.get(self, "swift_equip"))
			if hero:buff(Talent.SwiftEquipCooldown) == nil then
				J.Buff.affect(hero, Talent.SwiftEquipCooldown, 19).secondUse = hero:pointsInTalent(Talent.SWIFT_EQUIP)
					== 2
			elseif hero:buff(Talent.SwiftEquipCooldown):hasSecondUse() then
				hero:buff(Talent.SwiftEquipCooldown).secondUse = false
			end
			isSwiftEquipping = false
		end
		return true
	else
		isSwiftEquipping = false
		self:collect(hero.belongings.backpack)
		return false
	end
end

function KindOfWeapon:equipSecondary(hero: any): boolean
	isSwiftEquipping = false
	local Talent = J.Talent
	if hero.belongings:contains(self) and hero:hasTalent(Talent.SWIFT_EQUIP) then
		if hero:buff(Talent.SwiftEquipCooldown) == nil or hero:buff(Talent.SwiftEquipCooldown):hasSecondUse() then
			isSwiftEquipping = true
		end
	end

	local _wasInInv = hero.belongings:contains(self)
	self:detachAll(hero.belongings.backpack)

	if hero.belongings._secondWep == nil or hero.belongings._secondWep:doUnequip(hero, true) then
		hero.belongings._secondWep = self
		self:activate(hero)
		Talent.onItemEquipped(hero, self)
		J.Badges.validateDuelistUnlock()
		J.Item.updateQuickslot()

		self.cursedKnown = true
		if self.cursed then
			EquipableItem.equipCursed(hero)
			J.GLog.n(J.Messages.get(KindOfWeapon, "equip_cursed"))
		end

		hero:spendAndNext(self:timeToEquip(hero))
		if isSwiftEquipping then
			J.GLog.i(J.Messages.get(self, "swift_equip"))
			if hero:buff(Talent.SwiftEquipCooldown) == nil then
				J.Buff.affect(hero, Talent.SwiftEquipCooldown, 19).secondUse = hero:pointsInTalent(Talent.SWIFT_EQUIP)
					== 2
			elseif hero:buff(Talent.SwiftEquipCooldown):hasSecondUse() then
				hero:buff(Talent.SwiftEquipCooldown).secondUse = false
			end
			isSwiftEquipping = false
		end
		return true
	else
		isSwiftEquipping = false
		self:collect(hero.belongings.backpack)
		return false
	end
end

function KindOfWeapon:doUnequip(hero: any, collect: boolean, single: boolean?): boolean
	if single == nil then
		single = true
	end
	local second = hero.belongings._secondWep == self

	if second then
		--do this first so that the item can go to a full inventory
		hero.belongings._secondWep = nil
	end

	if EquipableItem.doUnequip(self, hero, collect, single) then
		if not second then
			hero.belongings._weapon = nil
		end
		return true
	else
		if second then
			hero.belongings._secondWep = self
		end
		return false
	end
end

-- min() and min(lvl)
function KindOfWeapon:min(lvl: number?): number
	if lvl == nil then
		return self:min(self:buffedLvl())
	end
	error("abstract method KindOfWeapon.min called on " .. tostring(Class.of(self)), 2)
end

-- max() and max(lvl)
function KindOfWeapon:max(lvl: number?): number
	if lvl == nil then
		return self:max(self:buffedLvl())
	end
	error("abstract method KindOfWeapon.max called on " .. tostring(Class.of(self)), 2)
end

function KindOfWeapon:damageRoll(owner: any): number
	if Class.isA(owner, J.Hero) then
		return J.Hero.heroDamageIntRange(self:min(), self:max())
	else
		return J.Random.NormalIntRange(self:min(), self:max())
	end
end

function KindOfWeapon:accuracyFactor(_owner: any, _target: any): number
	return 1
end

function KindOfWeapon:delayFactor(_owner: any): number
	return 1
end

function KindOfWeapon:reachFactor(_owner: any): number
	return 1
end

function KindOfWeapon:canReach(owner: any, target: number): boolean
	local reach = self:reachFactor(owner)
	local Dungeon = J.Dungeon
	if Dungeon.level:distance(owner.pos, target) > reach then
		return false
	else
		local passable = J.BArray.not_(Dungeon.level.solid, nil)
		for _, ch in J.Actor.chars() do
			if ch ~= owner then
				passable[ch.pos] = false
			end
		end

		local PathFinder = J.PathFinder
		PathFinder.buildDistanceMap(target, passable, reach)

		return PathFinder.distance[owner.pos] <= reach
	end
end

function KindOfWeapon:defenseFactor(_owner: any): number
	return 0
end

function KindOfWeapon:proc(_attacker: any, _defender: any, damage: number): number
	return damage
end

function KindOfWeapon:hitSound(pitch: number)
	J.Sample.INSTANCE:play(self._hitSound, 1, J.Jm.f32(pitch * self.hitSoundPitch))
end

return KindOfWeapon
