-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Item.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `defaultAction`, `image`, `quantity` and `level` share their names with methods, so
-- the fields are `_defaultAction`, `_image`, `_quantity` and `_level` (docs/PORTING.md section 3).
-- Overloads are one method each (section 9): `level()` reads and `level(n)` sets, as do `quantity`;
-- `upgrade()`/`upgrade(n)` and `degrade()`/`degrade(n)` tell the count by its type; `identify()` is
-- `identify(true)`; `execute(hero)` (no action) runs the default action; `collect()` collects into
-- the hero's backpack and `doPickUp(hero)` picks up at the hero's cell. An override of one of these
-- takes the missing argument the same way.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Item = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Item")
Class.implements(Item, J.Bundlable)

-- watabou's Reflection.newInstance: an object of the class, or nil (reported) when it cannot be
-- made
local function newInstance(cls: any): any
	local ok, object = pcall(function()
		return Class.instantiate(cls)
	end)
	if not ok then
		if J.Game.reportException then
			J.Game.reportException(object)
		else
			warn(tostring(object))
		end
		return nil
	end
	return object
end
Item.newInstance = newInstance

-- A class the original names as a literal (Foo.class), by its Java name. A simple name that two
-- modules share is found by its path (docs/PORTING.md section 3).
function Item.classFor(name: string): any
	local found = Class.byName(name)
	if found ~= nil then
		return found
	end
	-- not loaded yet: the module at its path defines it
	local path = string.gsub(name, "^com%.shatteredpixel%.shatteredpixeldungeon%.", "spd/")
	path = string.gsub(string.match(path, "^[^%$]+") :: string, "%.", "/")
	J.get(path)
	return Class.byName(name) or error("Item.classFor: no class " .. name, 2)
end

Item.TXT_TO_STRING_LVL = "%s %+d"
Item.TXT_TO_STRING_X = "%s x%d"

Item.TIME_TO_THROW = 1.0
Item.TIME_TO_PICK_UP = 1.0
Item.TIME_TO_DROP = 1.0

Item.AC_DROP = "DROP"
Item.AC_THROW = "THROW"

function Item:init()
	self._defaultAction = nil
	self.usesTargeting = false

	--TODO should these be private and accessed through methods?
	self._image = 0
	self.icon = -1 --used as an identifier for items with randomized images

	self.stackable = false
	self._quantity = 1
	self.dropsDownHeap = false

	self._level = 0

	self.levelKnown = false

	self.cursed = false
	self.cursedKnown = false

	-- Unique items persist through revival
	self.unique = false

	-- These items are preserved even if the hero's inventory is lost via unblessed ankh
	-- this is largely set by the resurrection window, items can override this to always be kept
	self.keptThoughLostInvent = false

	-- whether an item can be included in heroes remains
	self.bones = false

	self.customNoteID = -1
end

function Item.itemComparator(lhs: any, rhs: any): number
	return J.Generator.Category.order(lhs) - J.Generator.Category.order(rhs)
end

function Item:actions(_hero: any): any
	local actions = Class.make(J.ArrayList)
	actions:add(Item.AC_DROP)
	actions:add(Item.AC_THROW)
	return actions
end

function Item:actionName(action: string, _hero: any): string
	return J.Messages.get(self, "ac_" .. action)
end

-- doPickUp(hero) and doPickUp(hero, pos)
function Item:doPickUp(hero: any, pos: number?): boolean
	if pos == nil then
		return self:doPickUp(hero, hero.pos)
	end
	if self:collect(hero.belongings.backpack) then
		J.GameScene.pickUp(self, pos)
		J.Sample.INSTANCE:play(J.Assets.Sounds.ITEM)
		hero:spendAndNext(self:pickupDelay())
		return true
	else
		return false
	end
end

function Item:doDrop(hero: any)
	hero:spendAndNext(Item.TIME_TO_DROP)
	local pos = hero.pos
	J.Dungeon.level:drop(self:detachAll(hero.belongings.backpack), pos).sprite:drop(pos)
end

--resets an item's properties, to ensure consistency between runs
function Item:reset()
	self.keptThoughLostInvent = false
end

function Item:keptThroughLostInventory(): boolean
	return self.keptThoughLostInvent
end

-- the original's static thrower, made on first use
local function thrower(): any
	if Item.thrower == nil then
		local Listener = J.CellSelector.Listener
		local t = Class.make(Listener)
		t.onSelect = function(_, target: number?)
			if target ~= nil then
				Item.curItem:cast(Item.curUser, target)
			end
		end
		t.prompt = function(_): string
			return J.Messages.get(Item, "prompt")
		end
		Item.thrower = t
	end
	return Item.thrower
end

function Item:doThrow(_hero: any)
	J.GameScene.selectCell(thrower())
end

-- execute(hero, action), and execute(hero) for the default action
function Item:execute(hero: any, action: string?)
	if action == nil then
		local default = self:defaultAction()
		if default ~= nil then
			self:execute(hero, self:defaultAction())
		end
		return
	end

	J.GameScene.cancel()
	Item.curUser = hero
	Item.curItem = self

	if action == Item.AC_DROP then
		if hero.belongings.backpack:contains(self) or self:isEquipped(hero) then
			self:doDrop(hero)
		end
	elseif action == Item.AC_THROW then
		if hero.belongings.backpack:contains(self) or self:isEquipped(hero) then
			self:doThrow(hero)
		end
	end
end

--can be overridden if default action is variable
function Item:defaultAction(): string?
	return self._defaultAction
end

function Item:onThrow(cell: number)
	local heap = J.Dungeon.level:drop(self, cell)
	if not heap:isEmpty() then
		heap.sprite:drop(cell)
	end
end

--takes two items and merges them (if possible)
function Item:merge(other: any): any
	if self:isSimilar(other) then
		self._quantity += other._quantity
		other._quantity = 0
	end
	return self
end

-- collect(container), and collect() into the hero's backpack
function Item:collect(container: any?): boolean
	if container == nil then
		return self:collect(J.Dungeon.hero.belongings.backpack)
	end

	if self._quantity <= 0 then
		return true
	end

	local items = container.items

	if items:contains(self) then
		return true
	end

	local Bag = J.Bag
	for _, item in items do
		if Class.isA(item, Bag) and item:canHold(self) then
			if self:collect(item) then
				return true
			end
		end
	end

	if not container:canHold(self) then
		return false
	end

	local Dungeon = J.Dungeon
	if self.stackable then
		for _, item in items do
			if self:isSimilar(item) then
				item:merge(self)
				Item.updateQuickslot()
				if Dungeon.hero ~= nil and Dungeon.hero:isAlive() then
					J.Badges.validateItemLevelAquired(self)
					J.Talent.onItemCollected(Dungeon.hero, item)
					if self:isIdentified() then
						J.Catalog.setSeen(Class.of(self))
						J.Statistics.itemTypesDiscovered:add(Class.of(self))
					end
				end
				if J.TippedDart.lostDarts > 0 then
					local TippedDart = J.TippedDart
					local d = Class.make(J.Dart)
					d:quantity(TippedDart.lostDarts)
					TippedDart.lostDarts = 0
					if not d:collect() then
						--have to handle this in an actor as we can't manipulate the heap during pickup
						local Actor = J.Actor
						local a = Class.make(Actor)
						a._actPriority = Actor.VFX_PRIO
						a.act = function(this: any): boolean
							Dungeon.level:drop(d, Dungeon.hero.pos).sprite:drop()
							Actor.remove(this)
							return true
						end
						Actor.add(a)
					end
				end
				return true
			end
		end
	end

	if Dungeon.hero ~= nil and Dungeon.hero:isAlive() then
		J.Badges.validateItemLevelAquired(self)
		J.Talent.onItemCollected(Dungeon.hero, self)
		if self:isIdentified() then
			J.Catalog.setSeen(Class.of(self))
			J.Statistics.itemTypesDiscovered:add(Class.of(self))
		end
	end

	items:add(self)
	Dungeon.quickslot:replacePlaceholder(self)
	J.Collections.sort(items, Item.itemComparator)
	Item.updateQuickslot()
	return true
end

--returns a new item if the split was sucessful and there are now 2 items, otherwise null
function Item:split(amount: number): any
	if amount <= 0 or amount >= self:quantity() then
		return nil
	else
		--pssh, who needs copy constructors?
		local split = newInstance(Class.of(self))

		if split == nil then
			return nil
		end

		local copy = Class.make(J.Bundle)
		self:storeInBundle(copy)
		split:restoreFromBundle(copy)
		split:quantity(amount)
		self._quantity -= amount

		return split
	end
end

function Item:duplicate(): any
	local dupe = newInstance(Class.of(self))
	if dupe == nil then
		return nil
	end
	local copy = Class.make(J.Bundle)
	self:storeInBundle(copy)
	dupe:restoreFromBundle(copy)
	return dupe
end

function Item:detach(container: any): any
	if self._quantity <= 0 then
		return nil
	elseif self._quantity == 1 then
		if self.stackable then
			J.Dungeon.quickslot:convertToPlaceholder(self)
		end

		return self:detachAll(container)
	else
		local detached = self:split(1)
		Item.updateQuickslot()
		if detached ~= nil then
			detached:onDetach()
		end
		return detached
	end
end

function Item:detachAll(container: any): any
	J.Dungeon.quickslot:clearItem(self)

	for _, item in container.items do
		if item == self then
			container.items:remove(self)
			item:onDetach()
			container:grabItems() --try to put more items into the bag as it now has free space
			Item.updateQuickslot()
			return self
		elseif Class.isA(item, J.Bag) then
			local bag = item
			if bag:contains(self) then
				return self:detachAll(bag)
			end
		end
	end

	Item.updateQuickslot()
	return self
end

function Item:isSimilar(item: any): boolean
	return Class.of(self) == Class.of(item)
end

function Item:onDetach() end

--returns the true level of the item, ignoring all modifiers aside from upgrades
function Item:trueLevel(): number
	return self._level
end

-- level(): the persistant level of the item, only affected by modifiers which are persistent (e.g. curse infusion)
-- level(value): sets the level
function Item:level(value: number?): any
	if value == nil then
		return self._level
	end
	self._level = value

	Item.updateQuickslot()

	return self
end

--returns the level of the item, after it may have been modified by temporary boosts/reductions
--note that not all item properties should care about buffs/debuffs! (e.g. str requirement)
function Item:buffedLvl(): number
	--only the hero can be affected by Degradation
	local Dungeon = J.Dungeon
	local Degrade = J.Degrade
	if
		Dungeon.hero ~= nil
		and Dungeon.hero:buff(Degrade) ~= nil
		and (self:isEquipped(Dungeon.hero) or Dungeon.hero.belongings:contains(self))
	then
		return Degrade.reduceLevel(self:level())
	else
		return self:level()
	end
end

-- upgrade(), and upgrade(n) for n upgrades
function Item:upgrade(n: any?): any
	if type(n) == "number" then
		for _ = 1, n do
			self:upgrade()
		end

		return self
	end

	self._level += 1

	Item.updateQuickslot()

	return self
end

-- degrade(), and degrade(n) for n degrades
function Item:degrade(n: number?): any
	if n ~= nil then
		for _ = 1, n do
			self:degrade()
		end

		return self
	end

	self._level -= 1

	return self
end

function Item:visiblyUpgraded(): number
	return if self.levelKnown then self:level() else 0
end

function Item:buffedVisiblyUpgraded(): number
	return if self.levelKnown then self:buffedLvl() else 0
end

function Item:visiblyCursed(): boolean
	return self.cursed and self.cursedKnown
end

function Item:isUpgradable(): boolean
	return true
end

function Item:isIdentified(): boolean
	return self.levelKnown and self.cursedKnown
end

function Item:isEquipped(_hero: any): boolean
	return false
end

-- identify() is identify(true)
function Item:identify(byHero: boolean?): any
	if byHero == nil then
		byHero = true
	end

	local Dungeon = J.Dungeon
	if byHero and Dungeon.hero ~= nil and Dungeon.hero:isAlive() then
		J.Catalog.setSeen(Class.of(self))
		J.Statistics.itemTypesDiscovered:add(Class.of(self))
	end

	self.levelKnown = true
	self.cursedKnown = true
	Item.updateQuickslot()

	return self
end

function Item:onHeroGainExp(_levelPercent: number, _hero: any)
	--do nothing by default
end

function Item.evoke(hero: any)
	local Speck = J.Speck
	hero.sprite:emitter():burst(Speck.factory(Speck.EVOKE), 5)
end

function Item:title(): string
	local name = self:name()

	if self:visiblyUpgraded() ~= 0 then
		name = J.Messages.format(Item.TXT_TO_STRING_LVL, name, self:visiblyUpgraded())
	end

	if self._quantity > 1 then
		name = J.Messages.format(Item.TXT_TO_STRING_X, name, self._quantity)
	end

	return name
end

function Item:name(): string
	return self:trueName()
end

function Item:trueName(): string
	return J.Messages.get(self, "name")
end

function Item:image(): number
	return self._image
end

function Item:glowing(): any
	return nil
end

function Item:emitter(): any
	return nil
end

function Item:info(): string
	if J.Dungeon.hero ~= nil then
		local Notes = J.Notes
		local note = Notes.findCustomRecord(self.customNoteID)
		if note ~= nil then
			--we swap underscore(0x5F) with low macron(0x2CD) here to avoid highlighting in the item window
			return J.Messages.get(self, "custom_note", (string.gsub(note:title(), "_", "ˍ"))) .. "\n\n" .. self:desc()
		else
			note = Notes.findCustomRecord(Class.of(self))
			if note ~= nil then
				--we swap underscore(0x5F) with low macron(0x2CD) here to avoid highlighting in the item window
				return J.Messages.get(self, "custom_note_type", (string.gsub(note:title(), "_", "ˍ")))
					.. "\n\n"
					.. self:desc()
			end
		end
	end

	return self:desc()
end

function Item:desc(): string
	return J.Messages.get(self, "desc")
end

-- quantity() reads, quantity(value) sets
function Item:quantity(value: number?): any
	if value == nil then
		return self._quantity
	end
	self._quantity = value
	return self
end

--item's value in gold coins
function Item:value(): number
	return 0
end

--item's value in energy crystals
function Item:energyVal(): number
	return 0
end

function Item:virtual(): any
	local item = newInstance(Class.of(self))
	if item == nil then
		return nil
	end

	item._quantity = 0
	item._level = self._level
	return item
end

function Item:random(): any
	return self
end

function Item:status(): string?
	return if self._quantity ~= 1 then string.format("%d", self._quantity) else nil
end

function Item.updateQuickslot()
	J.GameScene.updateItemDisplays = true
end

local QUANTITY = "quantity"
local LEVEL = "level"
local LEVEL_KNOWN = "levelKnown"
local CURSED = "cursed"
local CURSED_KNOWN = "cursedKnown"
local QUICKSLOT = "quickslotpos"
local KEPT_LOST = "kept_lost"
local CUSTOM_NOTE_ID = "custom_note_id"

function Item:storeInBundle(bundle: any)
	bundle:put(QUANTITY, self._quantity)
	bundle:put(LEVEL, self._level)
	bundle:put(LEVEL_KNOWN, self.levelKnown)
	bundle:put(CURSED, self.cursed)
	bundle:put(CURSED_KNOWN, self.cursedKnown)
	local quickslot = J.Dungeon.quickslot
	if quickslot:contains(self) then
		bundle:put(QUICKSLOT, quickslot:getSlot(self))
	end
	bundle:put(KEPT_LOST, self.keptThoughLostInvent)
	if self.customNoteID ~= -1 then
		bundle:put(CUSTOM_NOTE_ID, self.customNoteID)
	end
end

function Item:restoreFromBundle(bundle: any)
	self._quantity = bundle:getInt(QUANTITY)
	self.levelKnown = bundle:getBoolean(LEVEL_KNOWN)
	self.cursedKnown = bundle:getBoolean(CURSED_KNOWN)

	local level = bundle:getInt(LEVEL)
	if level > 0 then
		self:upgrade(level)
	elseif level < 0 then
		self:degrade(-level)
	end

	self.cursed = bundle:getBoolean(CURSED)

	--only want to populate slots when restoring belongings
	if J.Belongings.bundleRestoring then
		if bundle:contains(QUICKSLOT) then
			J.Dungeon.quickslot:setSlot(bundle:getInt(QUICKSLOT), self)
		end
	end

	self.keptThoughLostInvent = bundle:getBoolean(KEPT_LOST)
	if bundle:contains(CUSTOM_NOTE_ID) then
		self.customNoteID = bundle:getInt(CUSTOM_NOTE_ID)
	end
end

function Item:targetingPos(user: any, dst: number): number
	return self:throwPos(user, dst)
end

function Item:throwPos(user: any, dst: number): number
	local Ballistica = J.Ballistica
	return Class.make(Ballistica, user.pos, dst, Ballistica.PROJECTILE).collisionPos
end

function Item:throwSound()
	J.Sample.INSTANCE:play(J.Assets.Sounds.MISS, 0.6, 0.6, 1.5)
end

function Item:cast(user: any, dst: number)
	local cell = self:throwPos(user, dst)
	user.sprite:zap(cell)
	user:busy()

	self:throwSound()

	local enemy = J.Actor.findChar(cell)
	J.QuickSlotButton.target(enemy)

	local delay = self:castDelay(user, cell)

	-- the missile's flight: its callback runs when it lands
	local function fly(to: any, callback: () -> ())
		user.sprite.parent:recycle(J.MissileSprite):reset(user.sprite, to, self, callback)
	end
	if enemy ~= nil then
		fly(enemy.sprite, function()
			Item.curUser = user
			local i = self:detach(user.belongings.backpack)
			if i ~= nil then
				i:onThrow(cell)
			end
			local Talent = J.Talent
			local curUser = Item.curUser
			if
				curUser:hasTalent(Talent.IMPROVISED_PROJECTILES)
				and not Class.isA(self, J.MissileWeapon)
				and curUser:buff(Talent.ImprovisedProjectileCooldown) == nil
			then
				if enemy ~= nil and enemy.alignment ~= curUser.alignment then
					J.Sample.INSTANCE:play(J.Assets.Sounds.HIT)
					local Buff = J.Buff
					Buff.affect(enemy, J.Blindness, 1 + curUser:pointsInTalent(Talent.IMPROVISED_PROJECTILES))
					Buff.affect(curUser, Talent.ImprovisedProjectileCooldown, 50)
				end
			end
			if user:buff(Talent.LethalMomentumTracker) ~= nil then
				user:buff(Talent.LethalMomentumTracker):detach()
				user:next()
			else
				user:spendAndNext(delay)
			end
		end)
	else
		fly(cell, function()
			Item.curUser = user
			local i = self:detach(user.belongings.backpack)
			user:spend(delay)
			if i ~= nil then
				i:onThrow(cell)
			end
			user:next()
		end)
	end
end

function Item:castDelay(_user: any, _cell: number): number
	return Item.TIME_TO_THROW
end

function Item:pickupDelay(): number
	return Item.TIME_TO_PICK_UP
end

Item.curUser = nil :: any
Item.curItem = nil :: any
function Item:setCurrent(hero: any)
	Item.curUser = hero
	Item.curItem = self
end

return Item
