-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/Heap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- `items` is a LinkedList, which the emulation makes an ArrayList with the Deque methods
-- (docs/PORTING.md section 4).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Heap = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.Heap")
Class.implements(Heap, J.Bundlable)

Heap.Type = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.items.Heap$Type", {
	"HEAP",
	"FOR_SALE",
	"CHEST",
	"LOCKED_CHEST",
	"CRYSTAL_CHEST",
	"TOMB",
	"SKELETON",
	"REMAINS",
})
local Type = Heap.Type

function Heap:init()
	self.type = Type.HEAP

	self.pos = 0

	self.sprite = nil
	self.seen = false
	self.haunted = false
	self.autoExplored = false --used to determine if this heap should count for exploration bonus
	self.hidden = false --sets alpha to 15%

	self.items = Class.make(J.LinkedList)
end

function Heap:open(hero: any)
	if self.type == Type.TOMB then
		J.Wraith.spawnAround(hero.pos)
	elseif self.type == Type.REMAINS or self.type == Type.SKELETON then
		local Speck = J.Speck
		J.CellEmitter.center(self.pos):start(Speck.factory(Speck.RATTLE), 0.1, 3)
	end

	if self.haunted then
		local Wraith = J.Wraith
		if Wraith.spawnAt(self.pos) == nil then
			hero.sprite:emitter():burst(J.ShadowParticle.CURSE, 6)
			hero:damage(hero.HP // 2, self)
			if not hero:isAlive() then
				J.Dungeon.fail(Wraith)
				local Messages = J.Messages
				J.GLog.n(Messages.capitalize(Messages.get(J.Char, "kill", Messages.get(Wraith, "name"))))
			end
		end
		J.Sample.INSTANCE:play(J.Assets.Sounds.CURSED)
	end

	self.type = Type.HEAP
	local bonus = J.RingOfWealth.tryForBonusDrop(hero, 1)
	if bonus ~= nil and not bonus:isEmpty() then
		self.items:addAll(0, bonus)
		J.RingOfWealth.showFlareForBonusDrop(self.sprite)
	end
	self.sprite:link()
	self.sprite:drop()
end

function Heap:setHauntedIfCursed(): any
	for _, item in self.items do
		if item.cursed then
			self.haunted = true
			item.cursedKnown = true
			break
		end
	end
	return self
end

function Heap:size(): number
	return self.items:size()
end

function Heap:pickUp(): any
	if self.items:isEmpty() then
		self:destroy()
		return nil
	end
	local item = self.items:removeFirst()
	if self.items:isEmpty() then
		self:destroy()
	elseif self.sprite ~= nil then
		self.sprite:view(self):place(self.pos)
	end

	return item
end

function Heap:peek(): any
	return self.items:peek()
end

function Heap:drop(item: any)
	self.hidden = false

	if item.stackable and self.type ~= Type.FOR_SALE then
		for _, i in self.items do
			if i:isSimilar(item) then
				item = i:merge(item)
				break
			end
		end
		self.items:remove(item)
	end

	--certain items always go on the bottom of a heap if possible
	if item.dropsDownHeap and self.type ~= Type.FOR_SALE then
		self.items:add(item)
	--lost backpack must always be on top of a heap
	elseif Class.isA(self:peek(), J.LostBackpack) then
		self.items:add(1, item)
	else
		self.items:addFirst(item)
	end

	if self.sprite ~= nil then
		self.sprite:view(self):place(self.pos)
	end

	if J.TippedDart.lostDarts > 0 then
		local TippedDart = J.TippedDart
		local d = Class.make(J.Dart)
		d:quantity(TippedDart.lostDarts)
		TippedDart.lostDarts = 0
		self:drop(d)
	end
end

function Heap:replace(a: any, b: any)
	self.hidden = false
	local index = self.items:indexOf(a)
	if index ~= -1 then
		self.items:removeAt(index)
		for _, i in self.items do
			if i:isSimilar(b) then
				i:merge(b)
				return
			end
		end
		self.items:add(index, b)
	end
end

function Heap:remove(a: any)
	self.hidden = false
	self.items:remove(a)
	if self.items:isEmpty() then
		self:destroy()
	elseif self.sprite ~= nil then
		self.sprite:view(self):place(self.pos)
	end
end

function Heap:burn()
	self.hidden = false

	if self.type ~= Type.HEAP then
		return
	end

	local burnt = false
	local evaporated = false

	local Bomb = J.Bomb
	for _, item in self.items:toArray() do
		if Class.isA(item, J.Scroll) and not item.unique then
			self.items:remove(item)
			burnt = true
		elseif Class.isA(item, J.Dewdrop) then
			self.items:remove(item)
			evaporated = true
		elseif Class.isA(item, J.MysteryMeat) or Class.isA(item, J.FrozenCarpaccio) then
			self:replace(item, J.ChargrilledMeat.cook(item._quantity))
			burnt = true
		elseif Class.isA(item, Bomb) then
			self.items:remove(item)
			item:explode(self.pos)
			if item:explodesDestructively() then
				--stop processing the burning, it will be replaced by the explosion.
				return
			else
				burnt = true
			end
		end
	end

	if burnt or evaporated then
		if J.Dungeon.level.heroFOV[self.pos] then
			if burnt then
				Heap.burnFX(self.pos)
			else
				Heap.evaporateFX(self.pos)
			end
		end

		if self:isEmpty() then
			self:destroy()
		elseif self.sprite ~= nil then
			self.sprite:view(self):place(self.pos)
		end
	end
end

--Note: should not be called to initiate an explosion, but rather by an explosion that is happening.
function Heap:explode()
	self.hidden = false

	--breaks open most standard containers, mimics die.
	if self.type == Type.CHEST or self.type == Type.SKELETON then
		self.type = Type.HEAP
		self.sprite:link()
		self.sprite:drop()
		return
	end

	if self.type ~= Type.HEAP then
		return
	else
		local Bomb = J.Bomb
		local ShatteredPot = J.Honeypot.ShatteredPot
		for _, item in self.items:toArray() do
			--unique items and equipment aren't affect by explosions
			if item.unique or item:isUpgradable() or Class.isA(item, J.EquipableItem) then
				continue
			end

			if Class.isA(item, J.Potion) then
				self.items:remove(item)
				item:shatter(self.pos)
			elseif Class.isA(item, ShatteredPot) then
				self.items:remove(item)
				item:destroyPot(self.pos)
			elseif Class.isA(item, Bomb) then
				self.items:remove(item)
				item:explode(self.pos)
				if item:explodesDestructively() then
					--stop processing current explosion, it will be replaced by the new one.
					return
				end
			else
				self.items:remove(item)
			end
		end

		if self:isEmpty() then
			self:destroy()
		elseif self.sprite ~= nil then
			self.sprite:view(self):place(self.pos)
		end
	end
end

function Heap:freeze()
	if self.type ~= Type.HEAP then
		return
	end

	local frozen = false
	local Bomb = J.Bomb
	for _, item in self.items:toArray() do
		if Class.isA(item, J.MysteryMeat) then
			self:replace(item, J.FrozenCarpaccio.cook(item))
			frozen = true
		elseif Class.isA(item, J.Potion) and not item.unique then
			self.items:remove(item)
			item:shatter(self.pos)
			frozen = true
		elseif Class.isA(item, Bomb) and item.fuse ~= nil then
			frozen = frozen or item.fuse:freeze()
		end
	end

	if frozen then
		if self:isEmpty() then
			self:destroy()
		elseif self.sprite ~= nil then
			self.sprite:view(self):place(self.pos)
		end
	end
end

function Heap.burnFX(pos: number)
	J.CellEmitter.get(pos):burst(J.ElmoParticle.FACTORY, 6)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
end

function Heap.evaporateFX(pos: number)
	local Speck = J.Speck
	J.CellEmitter.get(pos):burst(Speck.factory(Speck.STEAM), 5)
end

function Heap:isEmpty(): boolean
	return self.items == nil or self.items:size() == 0
end

function Heap:destroy()
	J.Dungeon.level.heaps:remove(self.pos)
	if self.sprite ~= nil then
		self.sprite:kill()
	end
	self.items:clear()
end

function Heap:title(): string
	local Messages = J.Messages
	local t = self.type
	if t == Type.FOR_SALE then
		local i = self:peek()
		if self:size() == 1 then
			return Messages.get(self, "for_sale", J.Shopkeeper.sellPrice(i), i:title())
		else
			return i:title()
		end
	elseif t == Type.CHEST then
		return Messages.get(self, "chest")
	elseif t == Type.LOCKED_CHEST then
		return Messages.get(self, "locked_chest")
	elseif t == Type.CRYSTAL_CHEST then
		return Messages.get(self, "crystal_chest")
	elseif t == Type.TOMB then
		return Messages.get(self, "tomb")
	elseif t == Type.SKELETON then
		return Messages.get(self, "skeleton")
	elseif t == Type.REMAINS then
		return Messages.get(self, "remains")
	else
		return self:peek():title()
	end
end

function Heap:info(): string
	local Messages = J.Messages
	local t = self.type
	if t == Type.CHEST then
		return Messages.get(self, "chest_desc")
	elseif t == Type.LOCKED_CHEST then
		return Messages.get(self, "locked_chest_desc")
	elseif t == Type.CRYSTAL_CHEST then
		if Class.isA(self:peek(), J.Artifact) then
			return Messages.get(self, "crystal_chest_desc", Messages.get(self, "artifact"))
		elseif Class.isA(self:peek(), J.Wand) then
			return Messages.get(self, "crystal_chest_desc", Messages.get(self, "wand"))
		else
			return Messages.get(self, "crystal_chest_desc", Messages.get(self, "ring"))
		end
	elseif t == Type.TOMB then
		return Messages.get(self, "tomb_desc")
	elseif t == Type.SKELETON then
		return Messages.get(self, "skeleton_desc")
	elseif t == Type.REMAINS then
		return Messages.get(self, "remains_desc")
	else
		return self:peek():info()
	end
end

local POS = "pos"
local SEEN = "seen"
local TYPE = "type"
local ITEMS = "items"
local HAUNTED = "haunted"
local AUTO_EXPLORED = "auto_explored"
local HIDDEN = "hidden"

function Heap:restoreFromBundle(bundle: any)
	self.pos = bundle:getInt(POS)
	self.seen = bundle:getBoolean(SEEN)
	self.type = Type.valueOf(bundle:getString(TYPE))

	self.items = Class.make(J.LinkedList, bundle:getCollection(ITEMS))
	self.items:removeAll(J.Collections.singletonList(nil))

	--remove any document pages that either don't exist anymore or that the player already has
	local DocumentPage = J.DocumentPage
	local Guidebook = J.Guidebook
	for _, item in self.items:toArray() do
		if
			Class.isA(item, DocumentPage)
			and (not item:document():pageNames():contains(item:page()) or item:document():isPageFound(item:page()))
		then
			self.items:remove(item)
		end
		if Class.isA(item, Guidebook) and J.Document.ADVENTURERS_GUIDE:isPageRead(0) then
			self.items:remove(item)
		end
	end

	self.haunted = bundle:getBoolean(HAUNTED)
	self.autoExplored = bundle:getBoolean(AUTO_EXPLORED)
	self.hidden = bundle:getBoolean(HIDDEN)
end

function Heap:storeInBundle(bundle: any)
	bundle:put(POS, self.pos)
	bundle:put(SEEN, self.seen)
	bundle:put(TYPE, self.type)
	bundle:put(ITEMS, self.items)
	bundle:put(HAUNTED, self.haunted)
	bundle:put(AUTO_EXPLORED, self.autoExplored)
	bundle:put(HIDDEN, self.hidden)
end

return Heap
