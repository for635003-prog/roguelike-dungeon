-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/weapon/missiles/darts/Dart.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The static `bow` is `Dart.bow`.

local J = require(script.Parent.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local MissileWeapon = J.MissileWeapon
local Dart = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.weapon.missiles.darts.Dart", MissileWeapon)

Dart.AC_TIP = "TIP"

Dart.bow = nil :: any

local function chargedShot(): any
	return J.Crossbow.ChargedShot
end

-- new WndBag.ItemSelector(){...}: an instance of the class once the windows package is ported
local function newItemSelector(): any
	local WndBag = J.WndBag
	return Class.make(WndBag.ItemSelector)
end

local makeItemSelector

function Dart:init()
	MissileWeapon.init(self)
	self.levelKnown = true
	self._image = J.ItemSpriteSheet.DART or 0
	self._hitSound = J.Assets.Sounds.HIT_ARROW
	self.hitSoundPitch = f32(1.3)

	self.tier = 1

	--infinite, even with penalties
	self.baseUses = 1000
	--all darts share a set ID
	self.setID = MissileWeapon.setIdOf(0, 0)

	self.processingChargedShot = false
	self.chargedShotPos = 0

	self.itemSelector = makeItemSelector()
end

function Dart:actions(hero: any): any
	local actions = MissileWeapon.actions(self, hero)
	actions:add(Dart.AC_TIP)
	return actions
end

function Dart:execute(hero: any, action: string?)
	MissileWeapon.execute(self, hero, action)
	if action == Dart.AC_TIP then
		J.GameScene.selectItem(self.itemSelector)
	end
end

-- min() and min(lvl)
function Dart:min(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.min(self)
	end
	local bow = Dart.bow
	if bow ~= nil then
		if not Class.isA(self, J.TippedDart) and J.Dungeon.hero:buff(chargedShot()) ~= nil then
			return bow:dartMin() --crossbow dart damage
				+ 4
				+ bow:buffedLvl() --ability increases base dmg by 50%, scaling by 50%
				+ lvl --another +1 per level (ring of sharpshooting)
		else
			return bow:dartMin() --crossbow dart damage
				+ lvl --another +1 per level (ring of sharpshooting)
		end
	else
		return 1 --1 base, down from 2
			+ lvl --scaling unchanged
	end
end

-- max() and max(lvl)
function Dart:max(lvl: number?): number
	if lvl == nil then
		return MissileWeapon.max(self)
	end
	local bow = Dart.bow
	if bow ~= nil then
		if not Class.isA(self, J.TippedDart) and J.Dungeon.hero:buff(chargedShot()) ~= nil then
			return bow:dartMax() --crossbow dart damage
				+ 4
				+ bow:buffedLvl() --ability increases base dmg by 50%, scaling by 50%
				+ 2 * lvl --another +2 per level (ring of sharpshooting)
		else
			return bow:dartMax() --crossbow dart damage
				+ 2 * lvl --another +2 per level (ring of sharpshooting)
		end
	else
		return 2 --2 base, down from 5
			+ 2 * lvl --scaling unchanged
	end
end

local function updateCrossbow()
	local Dungeon = J.Dungeon
	local Crossbow = J.Crossbow
	-- the original's branches, the first and the last of which clear the bow
	-- selene: allow(if_same_then_else)
	if Dungeon.hero == nil then
		Dart.bow = nil
	elseif Class.isA(Dungeon.hero.belongings:weapon(), Crossbow) then
		Dart.bow = Dungeon.hero.belongings:weapon()
	elseif Class.isA(Dungeon.hero.belongings:secondWep(), Crossbow) then
		--player can instant swap anyway, so this is just QoL
		Dart.bow = Dungeon.hero.belongings:secondWep()
	else
		Dart.bow = nil
	end
end

function Dart:crossbowHasEnchant(owner: any): boolean
	local bow = Dart.bow
	return bow ~= nil and bow.enchantment ~= nil and owner:buff(J.MagicImmune) == nil
end

function Dart:hasEnchant(type_: any, owner: any): boolean
	local bow = Dart.bow
	if bow ~= nil and bow:hasEnchant(type_, owner) then
		return true
	else
		return MissileWeapon.hasEnchant(self, type_, owner)
	end
end

function Dart:accuracyFactor(owner: any, target: any): number
	--don't update xbow here, as dart is the active weapon atm
	if Dart.bow ~= nil and owner:buff(chargedShot()) ~= nil then
		return J.Char.INFINITE_ACCURACY
	else
		return MissileWeapon.accuracyFactor(self, owner, target)
	end
end

function Dart:proc(attacker: any, defender: any, damage: number): number
	if Dart.bow ~= nil and not self.processingChargedShot then
		damage = Dart.bow:proc(attacker, defender, damage)
	end
	local dmg = MissileWeapon.proc(self, attacker, defender, damage)
	if not self.processingChargedShot then
		self:processChargedShot(defender, damage)
	end
	return dmg
end

function Dart:throwPos(user: any, dst: number): number
	updateCrossbow()
	return MissileWeapon.throwPos(self, user, dst)
end

function Dart:onThrow(cell: number)
	updateCrossbow()
	--we have to set this here, as on-hit effects can move the target we aim at
	self.chargedShotPos = cell
	MissileWeapon.onThrow(self, cell)
end

function Dart:processChargedShot(target: any, dmg: number)
	--don't update xbow here, as dart may be the active weapon atm
	self.processingChargedShot = true
	local Dungeon = J.Dungeon
	local bow = Dart.bow
	if self.chargedShotPos ~= -1 and bow ~= nil and Dungeon.hero:buff(chargedShot()) ~= nil then
		local PathFinder = J.PathFinder
		local Actor = J.Actor
		PathFinder.buildDistanceMap(self.chargedShotPos, Dungeon.level.passable, 3)
		--necessary to clone as some on-hit effects use Pathfinder
		local distance = J.JArray.clone(PathFinder.distance)
		for _, ch in Actor.chars() do
			if ch == target then
				local a = Class.make(Actor)
				a._actPriority = Actor.VFX_PRIO
				a.act = function(this: any): boolean
					if not ch:isAlive() then
						bow:onAbilityKill(Dungeon.hero, ch)
					end
					Actor.remove(this)
					return true
				end
				Actor.add(a)
			elseif distance[ch.pos] ~= Jm.INT_MAX then
				self:proc(Dungeon.hero, ch, dmg)
			end
		end
	end
	self.chargedShotPos = -1
	self.processingChargedShot = false
end

function Dart:decrementDurability()
	MissileWeapon.decrementDurability(self)
	local Dungeon = J.Dungeon
	if Dungeon.hero:buff(chargedShot()) ~= nil then
		Dungeon.hero:buff(chargedShot()):detach()
	end
end

function Dart:throwSound()
	updateCrossbow()
	if Dart.bow ~= nil then
		J.Sample.INSTANCE:play(J.Assets.Sounds.ATK_CROSSBOW, 1, J.Random.Float(f32(0.87), f32(1.15)))
	else
		MissileWeapon.throwSound(self)
	end
end

function Dart:info(): string
	updateCrossbow()
	local bow = Dart.bow
	if bow ~= nil and not bow:isIdentified() then
		local realBow = bow
		--create a temporary bow for IDing purposes
		Dart.bow = Class.make(J.Crossbow)
		local info = MissileWeapon.info(self)
		Dart.bow = realBow
		return info
	else
		return MissileWeapon.info(self)
	end
end

function Dart:isUpgradable(): boolean
	return false
end

function Dart:isIdentified(): boolean
	return true
end

function Dart:defaultQuantity(): number
	return 2
end

function Dart:value(): number
	return Jm.round(f32(MissileWeapon.value(self) / 2)) --half normal value
end

-- the item selector of the AC_TIP action (the field itemSelector): it reads Item.curItem and
-- Item.curUser, as the original's anonymous class does
makeItemSelector = function(): any
	local selector = newItemSelector()
	selector.textPrompt = function(_s: any): string
		return J.Messages.get(Dart, "prompt")
	end
	selector.preferredBag = function(_s: any): any
		return J.VelvetPouch
	end
	selector.itemSelectable = function(_s: any, item: any): boolean
		return Class.isA(item, J.Plant.Seed)
	end
	selector.onSelect = function(_s: any, item: any)
		if item == nil then
			return
		end

		local Item = J.Item
		local Messages = J.Messages
		local curItem = Item.curItem
		local maxToTip = math.min(curItem:quantity(), item:quantity() * 2)
		local maxSeedsToUse = (maxToTip + 1) // 2

		local singleSeedDarts

		local options: { string }

		if curItem:quantity() == 1 then
			singleSeedDarts = 1
			options = {
				Messages.get(Dart, "tip_one"),
				Messages.get(Dart, "tip_cancel"),
			}
		else
			singleSeedDarts = 2
			if maxToTip <= 2 then
				options = {
					Messages.get(Dart, "tip_two"),
					Messages.get(Dart, "tip_cancel"),
				}
			else
				options = {
					Messages.get(Dart, "tip_all", maxToTip, maxSeedsToUse),
					Messages.get(Dart, "tip_two"),
					Messages.get(Dart, "tip_cancel"),
				}
			end
		end

		local TippedDart = J.TippedDart
		local tipResult = TippedDart.getTipped(item, 1)

		local WndOptions = J.WndOptions
		local wnd = Class.make(
			WndOptions,
			Class.make(J.ItemSprite, item),
			Messages.titleCase(item:name()),
			Messages.get(Dart, "tip_desc", tipResult:name()) .. "\n\n" .. tipResult:desc(),
			table.unpack(options)
		)
		wnd.onSelect = function(this: any, index: number)
			WndOptions.onSelect(this, index)

			local curUser = Item.curUser
			local Dungeon = J.Dungeon
			if index == 0 and #options == 3 then
				if item:quantity() <= maxSeedsToUse then
					item:detachAll(curUser.belongings.backpack)
				else
					item:quantity(item:quantity() - maxSeedsToUse)
				end

				if maxToTip < curItem:quantity() then
					curItem:quantity(curItem:quantity() - maxToTip)
				else
					curItem:detachAll(curUser.belongings.backpack)
				end

				local newDart = TippedDart.getTipped(item, maxToTip)
				if not newDart:collect() then
					Dungeon.level:drop(newDart, curUser.pos).sprite:drop()
				end

				curUser:spend(1)
				curUser:busy()
				curUser.sprite:operate(curUser.pos)
			elseif (index == 1 and #options == 3) or (index == 0 and #options == 2) then
				item:detach(curUser.belongings.backpack)

				if curItem:quantity() <= singleSeedDarts then
					curItem:detachAll(curUser.belongings.backpack)
				else
					curItem:quantity(curItem:quantity() - singleSeedDarts)
				end

				local newDart = TippedDart.getTipped(item, singleSeedDarts)
				if not newDart:collect() then
					Dungeon.level:drop(newDart, curUser.pos).sprite:drop()
				end

				curUser:spend(1)
				curUser:busy()
				curUser.sprite:operate(curUser.pos)
			end
		end
		J.GameScene.show(wnd)
	end
	return selector
end

return Dart
