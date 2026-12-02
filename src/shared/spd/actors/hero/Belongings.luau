-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/hero/Belongings.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The fields `weapon`, `armor`, `artifact`, `misc`, `ring` and `secondWep` share their names with
-- the accessor methods, so they are `_weapon`, `_armor`, `_artifact`, `_misc`, `_ring` and
-- `_secondWep` (docs/PORTING.md sections 3 and 9); `lostInventory(boolean)` and `lostInventory()`
-- are one method (no argument reads). Iterable<Item>: `for _, item in belongings do` walks the
-- equipped items (weapon, armor, artifact, misc, ring, second weapon, as they were when the walk
-- started), then the backpack with its bags, as the original's ItemIterator does; that iterator
-- itself, with its remove(), is `belongings:iterator()`.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bag = J.Bag

local Belongings = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.Belongings")

local Backpack = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.hero.Belongings$Backpack", Bag)
Belongings.Backpack = Backpack

function Backpack:init()
	Bag.init(self)
	self._image = J.ItemSpriteSheet.BACKPACK or 0
end

function Backpack:capacity(): number
	local cap = Bag.capacity(self)
	for _, item in self.items do
		if Class.isA(item, Bag) then
			cap += 1
		end
	end
	local Dungeon = J.Dungeon
	if Dungeon.hero ~= nil and Dungeon.hero.belongings._secondWep ~= nil then
		--secondary weapons still occupy an inv. slot
		cap -= 1
	end
	return cap
end

function Belongings:init(owner: any)
	self.owner = owner

	self.backpack = Class.make(Backpack)
	self.backpack.owner = owner

	self._weapon = nil
	self._armor = nil
	self._artifact = nil
	self._misc = nil
	self._ring = nil

	--used when thrown weapons temporary become the current weapon
	self.thrownWeapon = nil

	--used to ensure that the duelist always uses the weapon she's using the ability of
	self.abilityWeapon = nil

	--used by the champion subclass
	self._secondWep = nil

	self.lostInvent = false
end

--*** these accessor methods are so that worn items can be affected by various effects/debuffs
-- we still want to access the raw equipped items in cases where effects should be ignored though,
-- such as when equipping something, showing an interface, or dealing with items from a dead hero

--normally the primary equipped weapon, but can also be a thrown weapon or an ability's weapon
function Belongings:attackingWeapon(): any
	if self.thrownWeapon ~= nil then
		return self.thrownWeapon
	end
	if self.abilityWeapon ~= nil then
		return self.abilityWeapon
	end
	return self:weapon()
end

--we cache whether belongings are lost to avoid lots of calls to hero.buff(LostInventory.class)
-- lostInventory(val) sets, lostInventory() reads
function Belongings:lostInventory(val: boolean?): boolean?
	if val ~= nil then
		self.lostInvent = val
		return nil
	end
	return self.lostInvent
end

local function kept(self: any, item: any): any
	if not self:lostInventory() or (item ~= nil and item:keptThroughLostInventory()) then
		return item
	else
		return nil
	end
end

function Belongings:weapon(): any
	return kept(self, self._weapon)
end

function Belongings:armor(): any
	return kept(self, self._armor)
end

function Belongings:artifact(): any
	return kept(self, self._artifact)
end

function Belongings:misc(): any
	return kept(self, self._misc)
end

function Belongings:ring(): any
	return kept(self, self._ring)
end

function Belongings:secondWep(): any
	return kept(self, self._secondWep)
end

-- ***

local WEAPON = "weapon"
local ARMOR = "armor"
local ARTIFACT = "artifact"
local MISC = "misc"
local RING = "ring"

local SECOND_WEP = "second_wep"

function Belongings:storeInBundle(bundle: any)
	self.backpack:storeInBundle(bundle)

	bundle:put(WEAPON, self._weapon)
	bundle:put(ARMOR, self._armor)
	bundle:put(ARTIFACT, self._artifact)
	bundle:put(MISC, self._misc)
	bundle:put(RING, self._ring)
	bundle:put(SECOND_WEP, self._secondWep)
end

Belongings.bundleRestoring = false

function Belongings:restoreFromBundle(bundle: any)
	Belongings.bundleRestoring = true
	self.backpack:clear()
	self.backpack:restoreFromBundle(bundle)

	self._weapon = bundle:get(WEAPON)
	if self:weapon() ~= nil then
		self:weapon():activate(self.owner)
	end

	self._armor = bundle:get(ARMOR)
	if self:armor() ~= nil then
		self:armor():activate(self.owner)
	end

	self._artifact = bundle:get(ARTIFACT)
	if self:artifact() ~= nil then
		self:artifact():activate(self.owner)
	end

	self._misc = bundle:get(MISC)
	if self:misc() ~= nil then
		self:misc():activate(self.owner)
	end

	self._ring = bundle:get(RING)
	if self:ring() ~= nil then
		self:ring():activate(self.owner)
	end

	self._secondWep = bundle:get(SECOND_WEP)
	if self:secondWep() ~= nil then
		self:secondWep():activate(self.owner)
	end

	Belongings.bundleRestoring = false
end

function Belongings:clear()
	self.backpack:clear()
	self._weapon = nil
	self._secondWep = nil
	self._armor = nil
	self._artifact = nil
	self._misc = nil
	self._ring = nil
end

function Belongings.preview(info: any, bundle: any)
	if bundle:contains(ARMOR) then
		local armor = bundle:get(ARMOR)
		if Class.isA(armor, J.ClassArmor) then
			info.armorTier = 6
		else
			info.armorTier = armor.tier
		end
	else
		info.armorTier = 0
	end
end

--ignores lost inventory debuff
function Belongings:getBags(): any
	local result = Class.make(J.ArrayList)

	result:add(self.backpack)

	for _, i in self do
		if Class.isA(i, Bag) then
			result:add(i)
		end
	end

	return result
end

function Belongings:getItem(itemClass: any): any
	local lostInvent = self:lostInventory()

	for _, item in self do
		if Class.isA(item, itemClass) then
			if not lostInvent or item:keptThroughLostInventory() then
				return item
			end
		end
	end

	return nil
end

function Belongings:getAllItems(itemClass: any): any
	local result = Class.make(J.ArrayList)

	local lostInvent = self:lostInventory()

	for _, item in self do
		if Class.isA(item, itemClass) then
			if not lostInvent or item:keptThroughLostInventory() then
				result:add(item)
			end
		end
	end

	return result
end

function Belongings:contains(contains: any): boolean
	local lostInvent = self:lostInventory()

	for _, item in self do
		if contains == item then
			if not lostInvent or item:keptThroughLostInventory() then
				return true
			end
		end
	end

	return false
end

function Belongings:getSimilar(similar: any): any
	local lostInvent = self:lostInventory()

	for _, item in self do
		if similar ~= item and similar:isSimilar(item) then
			if not lostInvent or item:keptThroughLostInventory() then
				return item
			end
		end
	end

	return nil
end

function Belongings:getAllSimilar(similar: any): any
	local result = Class.make(J.ArrayList)

	local lostInvent = self:lostInventory()

	for _, item in self do
		if item ~= similar and similar:isSimilar(item) then
			if not lostInvent or item:keptThroughLostInventory() then
				result:add(item)
			end
		end
	end

	return result
end

--triggers when a run ends, so ignores lost inventory effects
function Belongings:identify()
	for _, item in self do
		item:identify(false)
	end
end

function Belongings:observe()
	local Badges = J.Badges
	local Weapon = J.Weapon
	local Ring = J.Ring
	if self:weapon() ~= nil then
		if J.ShardOfOblivion.passiveIDDisabled() and Class.isA(self:weapon(), Weapon) then
			self:weapon():setIDReady()
		else
			self:weapon():identify()
			Badges.validateItemLevelAquired(self:weapon())
		end
	end
	if self:secondWep() ~= nil then
		if J.ShardOfOblivion.passiveIDDisabled() and Class.isA(self:secondWep(), Weapon) then
			self:secondWep():setIDReady()
		else
			self:secondWep():identify()
			Badges.validateItemLevelAquired(self:secondWep())
		end
	end
	if self:armor() ~= nil then
		if J.ShardOfOblivion.passiveIDDisabled() then
			self:armor():setIDReady()
		else
			self:armor():identify()
			Badges.validateItemLevelAquired(self:armor())
		end
	end
	if self:artifact() ~= nil then
		--oblivion shard does not prevent artifact IDing
		self:artifact():identify()
		Badges.validateItemLevelAquired(self:artifact())
	end
	if self:misc() ~= nil then
		if J.ShardOfOblivion.passiveIDDisabled() and Class.isA(self:misc(), Ring) then
			self:misc():setIDReady()
		else
			self:misc():identify()
			Badges.validateItemLevelAquired(self:misc())
		end
	end
	if self:ring() ~= nil then
		if J.ShardOfOblivion.passiveIDDisabled() then
			self:ring():setIDReady()
		else
			self:ring():identify()
			Badges.validateItemLevelAquired(self:ring())
		end
	end
	if J.ShardOfOblivion.passiveIDDisabled() then
		J.GLog.p(J.Messages.get(J.ShardOfOblivion, "identify_ready_worn"))
	end
	for _, item in self.backpack do
		if Class.isA(item, J.EquipableItem) or Class.isA(item, J.Wand) then
			item.cursedKnown = true
		end
	end
	J.Item.updateQuickslot()
end

function Belongings:uncurseEquipped()
	J.ScrollOfRemoveCurse.uncurse(
		self.owner,
		self:armor(),
		self:weapon(),
		self:artifact(),
		self:misc(),
		self:ring(),
		self:secondWep()
	)
end

function Belongings:randomUnequipped(): any
	if self.owner:buff(J.LostInventory) ~= nil then
		return nil
	end

	return J.Random.element(self.backpack.items)
end

function Belongings:charge(charge: number): number
	local count = 0

	for _, charger in self.owner:buffs(J.Wand.Charger) do
		charger:gainCharge(charge)
		count += 1
	end

	return count
end

-- the original's private ItemIterator
function Belongings:iterator(): any
	local b = self
	local index = 0

	local backpackIterator = b.backpack:iterator()

	local equipped = {}
	equipped[0], equipped[1], equipped[2] = b._weapon, b._armor, b._artifact
	equipped[3], equipped[4], equipped[5] = b._misc, b._ring, b._secondWep
	local backpackIndex = 6

	local it = {}
	function it.hasNext(_): boolean
		for i = index, backpackIndex - 1 do
			if equipped[i] ~= nil then
				return true
			end
		end

		return backpackIterator:hasNext()
	end

	function it.next(_): any
		while index < backpackIndex do
			local item = equipped[index]
			index += 1
			if item ~= nil then
				return item
			end
		end

		return backpackIterator:next()
	end

	function it.remove(_)
		if index == 0 then
			equipped[0] = nil
			b._weapon = nil
		elseif index == 1 then
			equipped[1] = nil
			b._armor = nil
		elseif index == 2 then
			equipped[2] = nil
			b._artifact = nil
		elseif index == 3 then
			equipped[3] = nil
			b._misc = nil
		elseif index == 4 then
			equipped[4] = nil
			b._ring = nil
		elseif index == 5 then
			equipped[5] = nil
			b._secondWep = nil
		else
			backpackIterator:remove()
		end
	end
	return it
end

Belongings.__iter = function(self: any)
	local it = self:iterator()
	local i = -1
	return function(): (number?, any)
		if it:hasNext() then
			i += 1
			return i, it:next()
		end
		return nil, nil
	end
end

return Belongings
